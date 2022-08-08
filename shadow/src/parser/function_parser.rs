use super::parser_types::*;
use crate::parser::Parser;
use crate::parser::ParserState;
use crate::token::Keyword;
use crate::token::Token;
use crate::token::TokenType;

use std::mem::take;

impl Parser {
    pub fn next_function(&self, node: &mut Function, state: &mut ParserState, token: &Token, allow_abstract: bool) {
        // Check if we care about this node
        if state.skip_node {
            // if we finished skipping the node
            if token.token_type == TokenType::CloseCurlyBrace {
                state.node_complete = true;
                return;
            }

            state.expect_type = false; // Ignore everything inside the function's body
            state.in_param_list = false;
            state.skip_first_curly = true; // Because we didn't read the first open braces
            state.skip_until_matching_token = Some(TokenType::CloseCurlyBrace);
            state.set_expected(TokenType::CloseCurlyBrace);
            return;
        }

        // If there were some attributes found attached, then push them to the function
        if !state.attribute_accumulator.is_empty() {
            node.attributes = take(&mut state.attribute_accumulator);
            state.consumed_tokens = true;
        }

        // If nothing is expected, the the next token should be the name of the function (stored in TokenType::Symbol)
        if state.expected_token == None {
            if token.token_type == TokenType::Symbol {
                node.name = token.raw_str.to_owned();
                state.expected_token = Some(TokenType::OpenParenthesis);
                return;
            }
            panic!("Expected function symbol but found: {:?}", token);
        }

        // Check for function return type
        if !state.in_curly_body && !state.in_param_list {
            // Check if a return type was specified right before a "{"
            if state.matches_expected(&TokenType::OpenCurlyBrace)
                && token.token_type == TokenType::Keyword(Keyword::RETURNARROW)
            {
                state.expect_type = true;
                return;
            }

            // Reading in function type (not a parameter type)
            if state.expect_type && (token.token_type == TokenType::Symbol || token.token_type == TokenType::DoubleColon) {
                state.set_expected(TokenType::Symbol);
                log::error!("Setting return type...");
                node.append_return_type(token.raw_str.to_owned());
                return;
            }

            if state.expect_type && token.token_type == TokenType::OpenCurlyBrace {
                state.expect_type = false; // Ignore everything inside the function's body
                state.in_param_list = false;
                state.skip_until_matching_token = Some(TokenType::CloseCurlyBrace);
                state.set_expected(TokenType::CloseCurlyBrace);
                return;
            }
        }

        // Check if we allow the function to be abstract
        if allow_abstract
            && (state.matches_expected(&TokenType::OpenCurlyBrace) || state.expect_type)
            && !state.in_curly_body
            && !state.in_param_list
        {
            // Allow the function definition to end on a semicolon
            if token.token_type == TokenType::Semicolon {
                node.is_abstract = true;
                state.node_complete = true;
                return;
            }
        }

        // Next, an open parenthesis
        if state.assert_token(TokenType::OpenParenthesis, &token.token_type) {
            // Set state and skip token
            state.in_param_list = true;
            state.set_expected(TokenType::CloseParenthesis);
            return;
        }

        // Detect when a close parenthesis happens
        if state.assert_token(TokenType::CloseParenthesis, &token.token_type) {
            // Set state and skip token
            state.in_param_list = false;
            state.set_expected(TokenType::OpenCurlyBrace);
            return;
        }

        // Read parameters of the function
        if state.in_param_list {
            log::trace!("{:?}  ---- {:?}", state.expected_token, state.expect_type);

            // Case: We expect TokenType::CloseParenthesis, but get "self". This means the function is for an instance, and not static
            // This will only match the shorthand "self" as a value, and not "self: Self"
            if state.matches_expected(&TokenType::CloseParenthesis)
                && token.token_type == TokenType::Keyword(Keyword::SELFVALUE)
            {
                node.is_static = false;
                return;
            }

            // Case: We expect to TokenType::CloseParenthesis, but get a comma. This means we expect a new param
            if state.matches_expected(&TokenType::CloseParenthesis) && token.token_type == TokenType::Comma {
                state.set_expected(TokenType::Symbol); // New param name incoming
                state.expect_type = false;
                return;
            }

            // Case: we expect a TokenType::Symbol and are reading in a parameter name
            if !state.expect_type && state.matches_expected(&TokenType::Symbol) {
                node.parameters.push(Variable::new(token.raw_str.to_owned())); // Create new param
                state.set_expected(TokenType::SingleColon); // Next token should be the colon
                return;
            }

            // Case: we expect a TokenType::Colon (after the name of a parameter)
            if state.assert_token(TokenType::SingleColon, &token.token_type) {
                state.expect_type = true;
                log::debug!("expecting type soon");
                state.set_expected(TokenType::Symbol);
                return;
            }

            // Case: we expect a TokenType::Symbol and are reading in a type
            if state.expect_type
                && (state.matches_expected(&TokenType::Symbol) || state.matches_expected(&TokenType::CloseParenthesis))
            {
                // If we are reading in a type
                // Special case: we are parsing in a "self: Self"
                if token.token_type == TokenType::Keyword(Keyword::SELFTYPE) {
                    // Remove the most recent parameter (though it should always be the first param too)
                    node.parameters
                        .pop()
                        .expect("Detected a \"self: Self\" but there was no parameter instantiated for \"self\"!");
                    node.is_static = false;
                    return;
                }

                // Special case: we are parsing a scoped VariableType (ex: std::string::String)
                if token.token_type == TokenType::DoubleColon || token.token_type == TokenType::Symbol {
                    // Set the type to the last param read in
                    node.parameters
                        .last_mut()
                        .expect("Found type, but no variable name")
                        .append_expected_type(token.raw_str.to_owned());

                    state.set_expected(TokenType::CloseParenthesis); // Optimistically expect to close
                    return;
                }

                // Detect end of parameter type with a ','
                if token.token_type == TokenType::Comma {
                    state.expect_type = false;
                    state.set_expected(TokenType::Symbol);
                    return;
                }

                // Case: we expect a TokenType::CloseParenthesis, but are reading in a new parameter name instead
                if state.matches_expected(&TokenType::CloseParenthesis) && token.token_type == TokenType::Symbol {
                    node.parameters.push(Variable::new(token.raw_str.to_owned())); // Create new param
                    state.set_expected(TokenType::SingleColon); // Next token should be the colon
                    state.expect_type = false;
                    return;
                }

                // Detect end of parameter type with a ')'
                if state.assert_token(TokenType::CloseParenthesis, &token.token_type) {
                    state.expect_type = false;
                    // Set state and skip token... Note: this is the second place we accept a ')'
                    state.in_param_list = false;
                    state.set_expected(TokenType::OpenCurlyBrace);
                    return;
                }

                // panic!("Unhandled case?");
            }

            // Case: We expect TokenType::CloseParenthesis, but get a symbol. This means we add a new param
            if state.matches_expected(&TokenType::CloseParenthesis) && token.token_type == TokenType::Symbol {
                state.set_expected(TokenType::SingleColon);
                node.parameters.push(Variable::new(token.raw_str.to_owned())); // Create new param
                return;
            }

            log::error!("Panicking! \n{:#?} \n------\n{:?}\n------\n{:#?}", state, token, node);

            panic!(
                "Something went wrong! Expected to read in parameters but didn't know what we are parsing at token: {:?} \n {:#?}",
                token, state
            );
        }
        // Next, parsing the body of the function
        // Detect when a close parenthesis happens
        if state.assert_token(TokenType::OpenCurlyBrace, &token.token_type) {
            // Ignore everything inside the function's body
            state.in_param_list = false;
            state.skip_until_matching_token = Some(TokenType::CloseCurlyBrace);
            state.set_expected(TokenType::CloseCurlyBrace);
            return;
        }

        // If we are done skipping the function's contents, then the token should be a "}"
        if state.assert_token(TokenType::CloseCurlyBrace, &token.token_type) {
            state.node_complete = true;
        }
    }
}
