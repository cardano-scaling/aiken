use chumsky::prelude::*;

use crate::{
    expr::UntypedExpr,
    parser::{
        error::{ParseError, Pattern},
        token::Token,
    },
};

/// Parses expressions that start with an opening parenthesis: either a
/// parenthesized (sequence of) expression(s) `( expr )`, or a tuple
/// `( a, b, ... )`.
///
/// Both are parsed as a single alternative so that everything up to the
/// first comma or closing parenthesis is only parsed once. Parsing them as
/// two separate alternatives makes the parser fully re-parse the inner
/// expression when the first alternative fails, which blows up
/// exponentially for nested parentheses (see #1377).
pub fn parser<'a>(
    sequence: Recursive<'a, Token, UntypedExpr, ParseError>,
    expression: Recursive<'a, Token, UntypedExpr, ParseError>,
) -> impl Parser<Token, UntypedExpr, Error = ParseError> + 'a {
    choice((just(Token::LeftParen), just(Token::NewLineLeftParen)))
        .ignore_then(sequence)
        .then(
            // When followed by a comma and at least one more element, this is
            // a tuple; otherwise, a parenthesized (sequence of) expression(s).
            just(Token::Comma)
                .ignore_then(
                    expression
                        .separated_by(just(Token::Comma))
                        .at_least(1)
                        .allow_trailing(),
                )
                .or_not()
                .then_ignore(just(Token::RightParen)),
        )
        .try_map(|(head, tail), span| match tail {
            None => Ok(super::block::wrap_assignment(head, span)),
            Some(tail) => {
                // A sequence of expressions (e.g. `( let x = 1 x, ... )`) is
                // not a valid tuple element; only a lone expression is.
                if matches!(head, UntypedExpr::Sequence { .. }) {
                    return Err(ParseError::expected_but_got(
                        Pattern::Token(Token::RightParen),
                        Pattern::Token(Token::Comma),
                        span,
                    ));
                }

                let mut elems = vec![head];
                elems.extend(tail);

                Ok(UntypedExpr::Tuple {
                    location: span,
                    elems,
                })
            }
        })
}

#[cfg(test)]
mod tests {
    use crate::assert_expr;

    #[test]
    fn parenthesized_expression() {
        assert_expr!("( ( ( 1 + 2 ) * 3 ) + 4 )");
    }

    #[test]
    fn parenthesized_sequence() {
        assert_expr!(
            r#"
            (
              let x = 4
              x + 5
            )
            "#
        );
    }

    #[test]
    fn tuple_after_parenthesized_head() {
        assert_expr!("( ( 1 + 2 ) * 3, 4, 5 )");
    }

    #[test]
    fn deeply_nested_parens_stay_linear() {
        use chumsky::Parser;

        // This would previously take an exponential amount of time to parse
        // (roughly 2x per extra parenthesized binary operator) — see #1377.
        let mut expr = "x0".to_string();
        for i in 1..64 {
            expr = format!("( {expr} + x{i} )");
        }

        let crate::parser::lexer::LexInfo { tokens, .. } =
            crate::parser::lexer::run(&expr).unwrap();

        let stream = chumsky::Stream::from_iter(
            crate::ast::Span::create(tokens.len(), 1),
            tokens.into_iter(),
        );

        assert!(crate::parser::expr::sequence().parse(stream).is_ok());
    }
}
