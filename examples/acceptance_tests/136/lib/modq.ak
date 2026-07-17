//// A BLS12-381 scalar-field arithmetic module: the 32-byte modulus `q`
//// appears at every reduction site and must be hoisted into a single
//// binding by the optimizer instead of being copied ~10 times.

pub const q: Int =
  52435875175126190479447740508185965837690552500527637822603658699938581184513

pub fn add(a: Int, b: Int) -> Int {
  ( a + b ) % q
}

pub fn mul(a: Int, b: Int) -> Int {
  a * b % q
}

test hoisted_constant_still_correct() {
  and {
    mul(q - 1, q - 1) == 1,
    add(q - 1, 1) == 0,
    mul(add(q - 1, 2), mul(q - 1, q - 1)) == 1,
  }
}
