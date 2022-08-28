use super::parser_types::*;
use crate::parser::Parser;
use crate::parser::ParserState;
use crate::token::Token;
use crate::token::TokenType;

use std::mem::take;

impl Parser {
    pub fn next_struct(&self, node: &mut Struct, state: &mut ParserState, token: &Token) {
        // Check if we care about this node
        if state.skip_node {
            // if we finished skipping the node
            if token.token_type == TokenType::CloseCurlyBrace {
                state.node_complete = true;
                return;
            }

            state.expect_type = false;
            state.in_curly_body = true;
            state.skip_first_curly = true; // Because we didn't read the first open braces
            state.skip_until_matching_token = Some(TokenType::CloseCurlyBrace);
            state.set_expected(TokenType::CloseCurlyBrace);
            return;
        }

        // If there were some attributes found attached, then push them to the struct
        if !state.attribute_accumulator.is_empty() {
            node.attributes = take(&mut state.attribute_accumulator);
            state.consumed_tokens = true
        }

        // If nothing is expected, the the next token should be the name of the function (stored in TokenType::Symbol)
        if state.expected_token == None {
            if token.token_type == TokenType::Symbol {
                node.name = token.raw_str.to_owned();
                state.expected_token = Some(TokenType::OpenCurlyBrace);
                return;
            }
            panic!("Expected struct symbol (name of struct) but found: {:?}", token);
        }

        // Next, an open curly brace
        if state.assert_token(TokenType::OpenCurlyBrace, &token.token_type) {
            // Set state and skip token
            state.in_curly_body = true;
            state.set_expected(TokenType::Symbol);
            return;
        }

        // Detect when a close parenthesis happens (must be when we don't expect a type)
        if token.token_type == TokenType::CloseCurlyBrace && !state.expect_type && state.in_curly_body {
            // Set state and skip token
            state.in_curly_body = false;
            state.node_complete = true;
            return;
        }

        // Read parameters of the function
        if state.in_curly_body {
            // Case: we expect a TokenType::Colon (and then followed by the type of the parameter)
            if state.assert_token(TokenType::SingleColon, &token.token_type) {
                state.expect_type = true;
                state.set_expected(TokenType::Symbol);
                return;
            }

            // Case: We expect TokenType::Symbol. This means we add a new variable in the struct
            if state.assert_token(TokenType::Symbol, &token.token_type) && !state.expect_type {
                let mut var = Variable::new(token.raw_str.to_owned()); // Create new param
                                                                       // check if it's supposed to be public
                if state.in_pub {
                    var.is_public = true;
                    state.in_pub = false; // indicate that the "pub" token was consumed
                }

                // Store variable and set next expected token
                node.members.push(var);
                state.set_expected(TokenType::SingleColon);
                return;
            }

            // Case: we expect a TokenType::Symbol and for it to be type of the last variable added
            if state.assert_token(TokenType::Symbol, &token.token_type) && state.expect_type {
                // Set the type to the last param read in
                node.members
                    .last_mut()
                    .expect("Found a type, but no variable/member name inside the struct")
                    .append_expected_type(token.raw_str.to_owned());

                state.expect_type = false;
                state.set_expected(TokenType::Comma); // Expect to close
                return;
            }

            // Case: A comma is next
            if state.assert_token(TokenType::Comma, &token.token_type) && !state.expect_type {
                state.set_expected(TokenType::Symbol); // Expect to close
                return;
            }

            panic!(
                "Something went wrong! Expected to read in struct members but didn't know what we are parsing at token: {:?}",
                token
            );
        }
    }
}
