use std::mem::take;

use super::parser_types::*;
use crate::parser::Parser;
use crate::parser::ParserState;
use crate::token::Keyword;
use crate::token::Token;
use crate::token::TokenType;

impl Parser {
    pub fn next_use(&self, node: &mut Use, state: &mut ParserState, token: &Token) {
        // If there is no expected type yet, that means the 'use' block just started
        if state.expected_token.is_none() {
            state.expected_token = Some(TokenType::Symbol);
        }

        // Check if semicolon first
        if token.token_type == TokenType::Semicolon {
            // Check if we can even end (expected type will be "::" if we can)
            if state.matches_expected(&TokenType::DoubleColon) && state.use_accumulator.len() == 0 {
                state.node_complete = true;
                state.expected_token = None;
                return;
            }

            log::debug!("checking if close paren {:#?}", state);
            panic!("Tried to end use statement when TokenType::Symbol was expected: {:#?}", token);
        }

        // Check if we are reading a symbol next, or a "*", or a CRATE/SUPER token
        if state.assert_token(TokenType::Symbol, &token.token_type)
            || (state.matches_expected(&TokenType::Symbol) && token.token_type == TokenType::ExpressionOperator)
            || (state.matches_expected(&TokenType::Symbol) && token.token_type == TokenType::Keyword(Keyword::CRATE))
            || (state.matches_expected(&TokenType::Symbol) && token.token_type == TokenType::Keyword(Keyword::SUPER))
            || (state.matches_expected(&TokenType::Symbol) && token.token_type == TokenType::Keyword(Keyword::SELFVALUE))
        {
            node.mod_path.push(PathPiece::Single(token.raw_str.to_owned()));
            state.expected_token = Some(TokenType::DoubleColon);
            return;
        }

        // Check if we are reading a "{"
        if state.matches_expected(&TokenType::Symbol) && token.token_type == TokenType::OpenCurlyBrace {
            state.expected_token = Some(TokenType::CloseCurlyBrace);
            return;
        }

        // Check if we expect a "}". In which we need to handle these types of imports a little differently
        if state.matches_expected(&TokenType::CloseCurlyBrace) {
            // If we detect a comma or a "*", then flush all the imports from use_accumulator
            if token.token_type == TokenType::Comma || token.token_type == TokenType::ExpressionOperator {
                node.mod_path.push(PathPiece::Multi(take(&mut state.use_accumulator)));
                return;
            }

            // If the current token is a symbol, then accumulate the token
            if token.token_type == TokenType::Symbol {
                state.use_accumulator.push(token.raw_str.to_owned());
                return;
            }

            if state.assert_token(TokenType::CloseCurlyBrace, &token.token_type) {
                node.mod_path.push(PathPiece::Multi(take(&mut state.use_accumulator)));
                state.expected_token = Some(TokenType::DoubleColon);
                return;
            }

            return;
        }

        // Check if the last token was a symbol, and the next one should be a "::" (semicolon case was checked earlier)
        if state.assert_token(TokenType::DoubleColon, &token.token_type) {
            state.expected_token = Some(TokenType::Symbol);
            return;
        }

        panic!(
            "Shadow was confused! \nAt token: {:#?} \nExpected token: {:#?}\n\nstate {:#?}",
            token,
            state.expected_token.as_ref().unwrap(),
            state
        );
    }
}
