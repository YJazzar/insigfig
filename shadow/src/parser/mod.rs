use std::fs::DirEntry;

use super::token::Keyword;
use super::token::Token;
use super::token::TokenType;
use super::transformer::attribute_resolver::AttributeResolver;
use parser_types::*;

mod function_parser;
mod impl_parser;
pub mod parser_types;
mod struct_parser;
mod trait_parser;
mod use_parser;

#[derive(Debug)]
pub struct ParserState {
    // 'in' used whenever things can have scopes i guess
    in_pub: bool,
    in_param_list: bool,
    in_attribute: bool,
    in_curly_body: bool,
    in_trait: bool,
    in_impl: bool,
    in_trait_fun: bool,
    in_impl_fun: bool,

    // If an attribute was just read in, then it will be accumulated here
    attribute_accumulator: Vec<String>,
    skip_node: bool, // Will be set to true when attribute_accumulator doesn't contain one of the things we're looking for

    // Used in conjunction with self.skip_until_matching_token
    token_accumulator: Vec<TokenType>,
    consumed_tokens: bool,

    // Helps accumulate the 'use' multi import thingies
    use_accumulator: Vec<String>,

    // An AST Node, that is not yet completely built out (currently being parsed)
    node_complete: bool,
    // To fast forward things until a specific token (ex: ignoring contents of a function block)
    skip_until_matching_token: Option<TokenType>,
    skip_first_curly: bool, // Changes how skip_until_matching_token matches the braces to skip

    // Temporary variable to store what the next expected token should be (if any)
    expected_token: Option<TokenType>,
    // Used to detect variable types (ex: parameter types in functions)
    expect_type: bool,
    expect_trait_type: bool, // Used when an impl is coupled with a trait
}
impl ParserState {
    pub fn new() -> ParserState {
        ParserState {
            in_pub: false,
            in_attribute: false,
            in_trait: false,
            in_impl: false,
            in_trait_fun: false,
            in_impl_fun: false,
            in_param_list: false,
            node_complete: false,
            skip_node: false,
            skip_first_curly: false,
            expect_type: false,
            expect_trait_type: false,
            in_curly_body: false,
            consumed_tokens: false,
            attribute_accumulator: Vec::new(),
            use_accumulator: Vec::new(),
            token_accumulator: Vec::new(),
            skip_until_matching_token: None,
            expected_token: None,
        }
    }
    pub fn set_expected(&mut self, expected_token: TokenType) {
        self.expected_token = Some(expected_token);
    }

    // Asserts an expected type, and checks if expected_token and current_t match them
    pub fn assert_token(&mut self, expected: TokenType, current_t: &TokenType) -> bool {
        return self.expected_token.as_ref().unwrap() == current_t && current_t == &expected;
    }

    // Checks if expected_token and current_t match
    pub fn matches_expected(&mut self, current_t: &TokenType) -> bool {
        return self.expected_token.as_ref().unwrap() == current_t;
    }
}

pub struct Parser {
    // For the root ast node, stores a list of exported items (used as the output of the parser)
    pub root_ast: Vec<Item>,
}
impl Parser {
    pub fn new() -> Parser {
        Parser { root_ast: Vec::new() }
    }

    pub fn parse_tokenized_item(&mut self, file_path: DirEntry, tokens: Vec<Token>) {
        let mut new_item = Item::new(file_path);

        // let mut attrs = Vec::new();

        // This runs like a glorified NFA
        let mut state = ParserState::new();
        let mut partial_node: Option<AstNode> = None;
        for token in tokens.iter() {
            log::info!("-------------------------------------------------------------");
            partial_node = self.next(partial_node, &mut state, &token);
            log::debug!("state: {:?}", state);
            log::debug!("token: {:?}", token);
            log::debug!("partial is: {:?}", partial_node);
            // log::info!("-------------------------------------------------------------");

            // Push new node if done:
            if state.node_complete == true && partial_node.is_some() {
                if !state.skip_node {
                    new_item.contents.push(partial_node.unwrap());
                }

                // reset states
                state = ParserState::new();
                partial_node = None;
            }
        }

        // log::debug!("attributes are: {:#?}", attrs);

        if partial_node.is_some() {
            panic!(
                "Finished tokenizing {:?}, but a partial_node was not accepted in the end: {:#?} \n\n {:#?}",
                new_item, partial_node, state
            );
        }

        self.root_ast.push(new_item);
    }

    fn next(&self, p_node: Option<AstNode>, state: &mut ParserState, token: &Token) -> Option<AstNode> {
        let mut partial_node = p_node;

        // Check if there is a "skip until matching" command queued up
        if state.skip_until_matching_token.is_some() {
            log::debug!("Skipping: {:?}", token);
            if state.skip_until_matching_token.as_ref().unwrap() != &TokenType::CloseCurlyBrace {
                panic!(
                    "Cannot skip to matching token on anything other than TokenType::OpenCurlyBrace... Tried to skip until: {:?}",
                    state.skip_until_matching_token
                );
            } else if token.token_type == TokenType::OpenCurlyBrace && state.skip_first_curly {
                state.skip_first_curly = false;
                return partial_node;
            } else if token.token_type == TokenType::OpenCurlyBrace && !state.skip_first_curly {
                state.token_accumulator.push(token.token_type.clone());
                return partial_node;
            } else if token.token_type == TokenType::CloseCurlyBrace && state.token_accumulator.len() > 0 {
                state.token_accumulator.pop();
                return partial_node;
            } else if token.token_type == TokenType::CloseCurlyBrace && state.token_accumulator.len() == 0 {
                state.skip_until_matching_token = None;
                // Note: we don't return here to signify to whoever wanted to skip to matching token that we are done skipping
            }
            // Skip on everything else
            else {
                return partial_node;
            }
        }

        // If we are parsing a directive, then it takes priority over other things
        // We will expect things that can actually have directives to retrieve them from the accumulator themselves
        if token.token_type == TokenType::Hashtag {
            // start of hashtag means we need to create the new vec element
            state.in_attribute = true;
            state.attribute_accumulator.push(token.raw_str.to_owned());
            return partial_node;
        } else if state.in_attribute && token.token_type == TokenType::CloseHardBracket {
            // If we need to end the current attribute
            state.in_attribute = false;
            state
                .attribute_accumulator
                .last_mut()
                .expect("An attribute was being read in, but no collection of it")
                .push_str(&token.raw_str);
            return partial_node;
        } else if state.in_attribute {
            // Attribute doesn't end yet
            state
                .attribute_accumulator
                .last_mut()
                .expect("An attribute was being read in, but no collection of it")
                .push_str(&token.raw_str);
            return partial_node;
        }

        // Flag this node as skip-able (we don't care about it since it doesn't have one of our attributes)
        if !state.consumed_tokens && !AttributeResolver::contains_allowed_attribute(&state.attribute_accumulator) {
            state.skip_node = true;
        }

        // Check simple things #1 - Check if "pub" modifier is present
        if token.token_type == TokenType::Keyword(Keyword::PUB) {
            state.in_pub = true;
            return partial_node;
        }

        // Check simple things #2 - Check if a lifetime is being read in
        if token.token_type == TokenType::Symbol && token.raw_str.chars().next().unwrap() == '\'' {
            return partial_node;
        }

        // Check simple things #3 - We skip useless modifiers ("&", "mut")
        if token.token_type == TokenType::Ampersand || token.token_type == TokenType::Keyword(Keyword::MUT) {
            return partial_node;
        }

        // All starting points when state is new
        if partial_node.is_none() {
            // Note: Put here anything you expect that doesn't depend on previous state (high level item components only)
            match &token.token_type {
                // Check any meaningful keywords, will be responsible for creating the partial node
                TokenType::Keyword(k_type) => {
                    partial_node = self.read_keyword(partial_node, state, k_type);
                }
                _ => (),
            };

            return partial_node;
        }

        // Context dependant things (aka partial_node was instantiated and we need to continue building it)
        match partial_node.as_mut().unwrap() {
            AstNode::Use(node) => self.next_use(node, state, token),
            AstNode::Function(node) => self.next_function(node, state, token, false),
            AstNode::Struct(node) => self.next_struct(node, state, token),
            AstNode::Trait(node) => self.next_trait(node, state, token),
            AstNode::Impl(node) => self.next_impl(node, state, token),
        };

        return partial_node;
    }

    // fn next_impl(&mut self, node: &Impl, state: &mut ParserState, token: &Token) {}

    // The function responsible for creating an AstNode object. next() calls this when partial_node is None
    fn read_keyword(&self, partial_node: Option<AstNode>, state: &mut ParserState, keyword: &Keyword) -> Option<AstNode> {
        match partial_node {
            // Keywords that don't depend on other things will be checked when the state is new/empty
            None => match keyword {
                Keyword::STRUCT => {
                    // Consume state.in_pub and return a Struct variant
                    let temp = Some(AstNode::Struct(Struct::new(state.in_pub)));
                    state.in_pub = false;
                    return temp;
                }
                Keyword::TRAIT => {
                    // Consume state.in_pub and return a Struct variant
                    let temp = Some(AstNode::Trait(Trait::new(state.in_pub)));
                    state.in_pub = false;
                    return temp;
                }
                Keyword::USE => return Some(AstNode::Use(Use::new())),
                Keyword::FN => {
                    // Consume state.in_pub and return a Struct variant
                    let temp = Some(AstNode::Function(Function::new(state.in_pub)));
                    state.in_pub = false;
                    return temp;
                }
                Keyword::IMPL => return Some(AstNode::Impl(Impl::new())),
                // Keyword::ENUM => return None, // TODO: not currently supported
                _ => None,
            },

            // Context dependant things
            Some(node) => match node {
                // Panic when we don't expect two keywords to follow each other
                _ => panic!("Found 'use' inside node: {:?}", node),
            },
        }
    }
}
