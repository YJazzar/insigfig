use std::fs::DirEntry;
use std::fs::File;
use std::io::{BufRead, BufReader};
use std::mem::take;

use crate::token::Token;

#[derive(Debug)]
pub struct Lexer {
    tokens: Vec<Token>,
    accumulator: String,
    start_colon: bool,
    start_string_literal: bool,
    start_dash: bool, // Set to true when prev character was a '-'
    start_comment: bool,
    start_multi_comment: bool, // for multi line comments
    inside_comment: bool,
}

impl Lexer {
    pub fn new() -> Lexer {
        Lexer {
            tokens: Vec::new(),
            accumulator: String::new(),
            start_colon: false,
            start_dash: false,
            start_comment: false,
            start_multi_comment: false,
            start_string_literal: false,
            inside_comment: false,
        }
    }

    pub fn process_file(
        &mut self,
        file_path: DirEntry,
        trace_tokens_print: bool,
        trace_formatted_print: bool,
    ) -> (DirEntry, Vec<Token>) {
        log::info!("Received the filepath: {:?}", file_path);

        let input = File::open(file_path.path()).unwrap_or_else(|_| panic!("Could not open the file: {:?}", &file_path));
        let buffered = BufReader::new(input);

        buffered.lines().for_each(|line| match line {
            Ok(value) => self.process_line(value),
            Err(error) => log::error!("Error reading line: {:#?}", error),
        });

        if trace_tokens_print {
            for t in &self.tokens {
                if trace_formatted_print {
                    log::trace!("{:#?}", t);
                } else {
                    log::trace!("{:?}", t);
                }
            }
        }

        let moved_tokens = take(&mut self.tokens);
        (file_path, moved_tokens)
    }

    fn process_line(&mut self, line: String) {
        self.flush_accumulator(); // to reset state
                                  // log::trace!("line {:#?}", line);
        if line.is_empty() {
            return;
        }

        // If a multi-line comment is in progress and has no end in sight
        if self.start_multi_comment && !line.contains("*/") {
            return;
        }

        let mut filtered_line = &line[..];
        // If the line does contain the end tag
        if self.start_multi_comment {
            let index = line
                .chars()
                .position(|c| c == '*')
                .expect("Cant find '*' in string even though \"*/\" is contained in it??");
            self.accumulator.truncate(0);
            self.start_multi_comment = false;
            self.flush_accumulator(); // to reset state
            filtered_line = &filtered_line[(index + 2)..];
        }

        for grapheme in filtered_line.chars() {
            // Case: comment ongoing
            if self.inside_comment {
                continue;
            }
            // Case: catch when /* started in the same line and ends on the same line
            else if self.start_multi_comment && filtered_line.contains("*/") {
                self.accumulator.push(grapheme);
                if self.accumulator.contains("*/") {
                    self.accumulator.truncate(0);
                    self.start_multi_comment = false;
                    self.flush_accumulator(); // to reset state
                }
                continue;
            }
            // Case: string ongoing
            else if self.start_string_literal {
                self.accumulator.push(grapheme);

                // End of string
                if grapheme == '"' {
                    self.flush_accumulator();
                }
                continue;
            }
            // Case flush accumulator
            else if grapheme.is_whitespace() {
                self.flush_accumulator();
                continue;
            }
            // Case: a comment is starting (must be checked before operator)
            else if grapheme == '/' {
                // Second forward slash
                if self.start_comment {
                    self.inside_comment = true;
                    self.accumulator.push(grapheme);
                    continue;
                }
                self.flush_accumulator();
                self.start_comment = true;
                self.accumulator.push(grapheme);
                continue;
            } else if self.start_comment && grapheme == '*' {
                self.start_multi_comment = true;
                self.accumulator.truncate(0);
                // if the rest of the line doesn't contain the end of the comment, then skip
                if !filtered_line.contains("*/") {
                    return;
                }
                continue;
            }
            // Case: A forward slash was present, but it's not being used as a comment
            else if self.start_comment {
                self.flush_accumulator();
            }
            // Case: a colon is starting (must be checked before operator)
            else if grapheme == ':' {
                // Second colon
                if self.start_colon {
                    self.accumulator.push(grapheme);
                    self.flush_accumulator();
                    continue;
                }
                self.flush_accumulator();
                self.start_colon = true;
                self.accumulator.push(grapheme);
                continue;
            }
            // Case: A colon started, but it's only a single colon
            else if self.start_colon {
                self.flush_accumulator();
            }
            // Case: a string is starting
            else if grapheme == '"' {
                // Second quote
                if self.start_string_literal {
                    self.accumulator.push(grapheme);
                    self.flush_accumulator();
                    continue;
                }
                self.flush_accumulator();
                self.start_string_literal = true;
                self.accumulator.push(grapheme);
                continue;
            }
            // Check a possible "->"
            else if grapheme == '-' {
                self.start_dash = true;
                self.accumulator.push(grapheme);
                continue;
            } else if self.start_dash {
                self.start_dash = false;
                if grapheme == '>' {
                    self.accumulator.push(grapheme);
                    self.flush_accumulator();
                } else {
                    self.flush_accumulator();
                }
                continue;
            }
            // Case: single character tokens
            else if Token::is_single_char_token(grapheme) {
                self.flush_accumulator();
                self.tokens.push(Token::new(&grapheme.to_string()));
                continue;
            }

            self.accumulator.push(grapheme);
        }

        self.flush_accumulator();
    }

    fn flush_accumulator(&mut self) {
        if !self.accumulator.is_empty() && !self.inside_comment && !self.start_multi_comment {
            self.accumulator = Token::filter_lifetime(&self.accumulator);
            if !self.accumulator.is_empty() {
                self.tokens.push(Token::new(&self.accumulator));
            }
        }

        // Reset state
        self.start_colon = false;
        self.start_comment = false;
        self.start_string_literal = false;
        self.inside_comment = false;
        self.accumulator.truncate(0);
    }
}
