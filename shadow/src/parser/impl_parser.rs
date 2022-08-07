use super::parser_types::*;
use crate::parser::Parser;
use crate::parser::ParserState;
use crate::token::Keyword;
use crate::token::Token;
use crate::token::TokenType;

use std::mem::take;

impl Parser {
    pub fn next_impl(&self, node: &mut Impl, state: &mut ParserState, token: &Token) {
        // Check if we care about this node
        if state.skip_node {
            // if we finished skipping the node
            if token.token_type == TokenType::CloseCurlyBrace {
                state.node_complete = true;
                return;
            }

            state.in_impl = true;
            state.in_impl_fun = false;
            state.skip_first_curly = true; // Because we didn't read the first open braces
            state.skip_until_matching_token = Some(TokenType::CloseCurlyBrace);
            state.set_expected(TokenType::CloseCurlyBrace);
            return;
        }
        // If there were some attributes found attached, then push them to the struct
        if !state.attribute_accumulator.is_empty() && node.attributes.is_empty() {
            node.attributes = take(&mut state.attribute_accumulator);
            state.consumed_tokens = true
        }

        // If nothing is expected, the the next token should be the name of the function (stored in TokenType::Symbol)
        if node.name.is_empty() {
            if token.token_type == TokenType::Symbol {
                node.name = token.raw_str.to_owned();
                state.expected_token = Some(TokenType::OpenCurlyBrace);
                return;
            }
            panic!("Expected trait symbol (aka name of trait) but found: {:?}", token);
        }

        // If we are still not inside the main body yet
        if !state.in_impl && !state.in_impl_fun {
            // Check if we have a trait name already
            if state.assert_token(TokenType::Symbol, &token.token_type) && state.expect_trait_type {
                node.trait_name = Some(token.raw_str.to_owned());
                state.set_expected(TokenType::OpenCurlyBrace);
                return;
            }

            // Next, an open curly brace
            if state.assert_token(TokenType::OpenCurlyBrace, &token.token_type) {
                // Set state and skip token
                state.in_impl = true;
                state.expected_token = None; // self.next_function assumes this to start parsing
                return;
            }

            // If curly brace fails, test if this impl is for a specific trait
            if state.matches_expected(&TokenType::OpenCurlyBrace) && token.token_type == TokenType::Keyword(Keyword::FOR) {
                state.expect_trait_type = true;
                state.set_expected(TokenType::Symbol);
                return;
            }
        }

        // Detect when a close parenthesis happens
        if token.token_type == TokenType::CloseCurlyBrace && state.in_impl && !state.in_impl_fun {
            // Set state and skip token
            state.in_impl = false;
            state.node_complete = true;
            return;
        }

        // Read parameters of the function
        if state.in_impl {
            // Case: we need to start a new function, and the previous function is done running
            // We know the prev function is done parsing when the expected symbol is a "}"
            if state.expected_token == None && token.token_type == TokenType::Keyword(Keyword::FN) {
                node.functions.push(Function::new(state.in_pub)); // "pub" is always implied inside traits
                state.in_pub = false; // Consume the pub keyword
                state.expected_token = None; // self.next_function assumes this to start parsing
                state.in_impl_fun = true;
                return;
            }

            if state.in_impl_fun {
                // Parse the function
                self.next_function(node.get_last_fun(), state, token, true);
                // Override state.node_complete (we will only allow setting it to happen when a close curly brace is detected)
                if state.node_complete {
                    state.node_complete = false;
                    state.in_param_list = false;
                    state.in_impl_fun = false;
                    state.expected_token = None;
                }
                return;
            }
        }

        panic!(
            "Something went wrong! Expected to read in a function definition inside trait, but didn't know what we are parsing at token: {:?}",
            token
        );
    }
}
