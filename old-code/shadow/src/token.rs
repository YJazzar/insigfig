use regex::Regex;

#[allow(clippy::upper_case_acronyms)]
#[derive(Debug, PartialEq, Clone)]
pub enum Keyword {
    AS,
    BREAK,
    CONST,
    CONTINUE,
    CRATE,
    ELSE,
    ENUM,
    EXTERN,
    FALSE,
    FN,
    FOR,
    IF,
    IMPL,
    IN,
    LET,
    LOOP,
    MATCH,
    MOD,
    MOVE,
    MUT,
    PUB,
    REF,
    RETURN,
    SELFVALUE,
    SELFTYPE,
    STATIC,
    STRUCT,
    SUPER,
    TRAIT,
    TRUE,
    TYPE,
    UNSAFE,
    USE,
    WHERE,
    WHILE,
    RETURNARROW,
}

#[derive(Debug, PartialEq, Clone)]
pub enum TokenType {
    Number,
    Keyword(Keyword), // Any string with special meaning in rust
    Symbol,           // Any string we don't know means what
    StringLiteral,
    ExpressionOperator,
    DotOperator,
    Equal,
    Comma,
    SingleColon,
    DoubleColon,
    Semicolon,
    Hashtag,
    Ampersand,
    OpenParenthesis,
    OpenHardBracket,
    OpenCurlyBrace,
    CloseParenthesis,
    CloseHardBracket,
    CloseCurlyBrace,
}

#[derive(Debug)]
pub struct Token {
    pub token_type: TokenType,
    pub raw_str: String,
}

impl Token {
    pub fn new(lexeme: &str) -> Token {
        let processed_lexeme = Token::filter_lifetime(lexeme);
        Token {
            token_type: Token::get_type(&processed_lexeme),
            raw_str: processed_lexeme,
        }
    }
    pub fn filter_lifetime(lexeme: &str) -> String {
        let re = Regex::new(r"<(\s*'.*,\s*)*(\s*'\w*)?").unwrap();
        let re2 = Regex::new(r"<>").unwrap();

        let result = re.replace(lexeme, "<").to_string(); // Remove lifetimes
        let result = re2.replace(&result, ""); // Remove empty brackets

        result.to_string()
    }

    pub fn get_type(lexeme: &str) -> TokenType {
        if lexeme.parse::<f64>().is_ok() {
            return TokenType::Number;
        }

        match Token::is_keyword(lexeme) {
            Some(keyword_type) => return TokenType::Keyword(keyword_type),
            None => (),
        }

        if Token::is_expression_operator(lexeme) {
            return TokenType::ExpressionOperator;
        }

        let mut start_string = false;
        if let Some(value) = lexeme.chars().next() {
            if value == '"' {
                start_string = true;
            }
        }

        match lexeme.chars().last() {
            Some('"') if start_string => return TokenType::StringLiteral,
            _ => (),
        }

        match lexeme {
            "=" => TokenType::Equal,
            "," => TokenType::Comma,
            ";" => TokenType::Semicolon,
            "#" => TokenType::Hashtag,
            "(" => TokenType::OpenParenthesis,
            ")" => TokenType::CloseParenthesis,
            "{" => TokenType::OpenCurlyBrace,
            "}" => TokenType::CloseCurlyBrace,
            "[" => TokenType::OpenHardBracket,
            "]" => TokenType::CloseHardBracket,
            "." => TokenType::DotOperator,
            "::" => TokenType::DoubleColon,
            ":" => TokenType::SingleColon,
            "&" => TokenType::Ampersand,
            _ => TokenType::Symbol,
        }
    }

    pub fn is_expression_operator(lexeme: &str) -> bool {
        matches!(lexeme, "+" | "-" | "/" | "*" | "%")
    }

    pub fn is_keyword(lexeme: &str) -> Option<Keyword> {
        match lexeme {
            "as" => Some(Keyword::AS),
            "break" => Some(Keyword::BREAK),
            "const" => Some(Keyword::CONST),
            "continue" => Some(Keyword::CONTINUE),
            "crate" => Some(Keyword::CRATE),
            "else" => Some(Keyword::ELSE),
            "enum" => Some(Keyword::ENUM),
            "extern" => Some(Keyword::EXTERN),
            "false" => Some(Keyword::FALSE),
            "fn" => Some(Keyword::FN),
            "for" => Some(Keyword::FOR),
            "if" => Some(Keyword::IF),
            "impl" => Some(Keyword::IMPL),
            "in" => Some(Keyword::IN),
            "let" => Some(Keyword::LET),
            "loop" => Some(Keyword::LOOP),
            "match" => Some(Keyword::MATCH),
            "mod" => Some(Keyword::MOD),
            "move" => Some(Keyword::MOVE),
            "mut" => Some(Keyword::MUT),
            "pub" => Some(Keyword::PUB),
            "ref" => Some(Keyword::REF),
            "return" => Some(Keyword::RETURN),
            "self" => Some(Keyword::SELFVALUE),
            "Self" => Some(Keyword::SELFTYPE),
            "static" => Some(Keyword::STATIC),
            "struct" => Some(Keyword::STRUCT),
            "super" => Some(Keyword::SUPER),
            "trait" => Some(Keyword::TRAIT),
            "true" => Some(Keyword::TRUE),
            "type" => Some(Keyword::TYPE),
            "unsafe" => Some(Keyword::UNSAFE),
            "use" => Some(Keyword::USE),
            "where" => Some(Keyword::WHERE),
            "while" => Some(Keyword::WHILE),
            "->" => Some(Keyword::RETURNARROW),
            _ => None,
        }
    }

    pub fn is_single_char_token(character: char) -> bool {
        if Token::is_expression_operator(&character.to_string()) {
            return true;
        }

        matches!(
            character,
            '=' | '#' | ',' | ';' | '(' | ')' | '{' | '}' | '[' | ']' | '.' | '-' | '&'
        )

        // match character {
        //     '=' => true,
        //     '#' => true,
        //     ',' => true,
        //     ';' => true,
        //     '(' => true,
        //     ')' => true,
        //     '{' => true,
        //     '}' => true,
        //     '[' => true,
        //     ']' => true,
        //     '.' => true,
        //     '-' => true,
        //     '&' => true,
        //     _ => false,
        // }
    }
}
