//// Edge cases for the raw typed builtin list representation of
//// List<G1Element> / List<G2Element>.

use aiken/builtin

const g1: G1Element =
  builtin.bls12_381_g1_uncompress(
    #"97f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb",
  )

const g2: G2Element =
  builtin.bls12_381_g2_uncompress(
    #"93e02b6052719f607dacd3a088274f65596bd0d09920b61ab5da61bbdc7f5049334cf11213945d57e5ac7d055d042b7e024aa2b2f08f0a91260805272dc51051c6e47ad4fa403b02b4510b647ae3d1770bac0326a805bbefd48056c8c121bdb8",
  )

/// A module constant holding a G1 list: evaluated at compile time to a
/// typed constant, which the shrinker must decompose for serialization.
const two_gens: List<G1Element> = [g1, g1]

pub type PointBag {
  points: List<G1Element>,
  label: ByteArray,
}

fn my_map(xs: List<a>, f: fn(a) -> b) -> List<b> {
  when xs is {
    [] -> []
    [x, ..rest] -> [f(x), ..my_map(rest, f)]
  }
}

fn my_length(xs: List<a>) -> Int {
  when xs is {
    [] -> 0
    [_, ..rest] -> 1 + my_length(rest)
  }
}

fn sum_points(xs: List<G1Element>) -> G1Element {
  when xs is {
    [] -> builtin.bls12_381_g1_scalar_mul(0, g1)
    [x, ..rest] -> builtin.bls12_381_g1_add(x, sum_points(rest))
  }
}

// -- literals, cons, pattern matching ---------------------------------------

test literal_and_destructure() {
  let pts = [g1, g1, g1]
  expect [a, b, ..rest] = pts
  and {
    builtin.bls12_381_g1_equal(a, g1),
    builtin.bls12_381_g1_equal(b, g1),
    my_length(rest) == 1,
  }
}

test cons_and_spread() {
  let pts = [g1, ..two_gens]
  my_length(pts) == 3 && builtin.bls12_381_g1_equal(
    sum_points(pts),
    builtin.bls12_381_g1_scalar_mul(3, g1),
  )
}

test when_patterns() {
  let pts = [builtin.bls12_381_g1_scalar_mul(2, g1), g1]
  when pts is {
    [] -> False
    [_only] -> False
    [two, one, ..] ->
      builtin.bls12_381_g1_equal(
        two,
        builtin.bls12_381_g1_scalar_mul(2, one),
      )
  }
}

test builtin_head_tail() {
  let pts = [g1, builtin.bls12_381_g1_scalar_mul(5, g1)]
  let h = builtin.head_list(pts)
  let t = builtin.tail_list(pts)
  builtin.bls12_381_g1_equal(h, g1) && when t is {
    [five] ->
      builtin.bls12_381_g1_equal(five, builtin.bls12_381_g1_scalar_mul(5, g1))
    _ -> False
  }
}

// -- generic (monomorphized) functions --------------------------------------

test generic_map_and_fold() {
  let pts = my_map([1, 2, 3], fn(k) { builtin.bls12_381_g1_scalar_mul(k, g1) })
  builtin.bls12_381_g1_equal(
    sum_points(pts),
    builtin.bls12_381_g1_scalar_mul(6, g1),
  )
}

// -- module constant --------------------------------------------------------

test module_constant_list() {
  builtin.bls12_381_g1_equal(
    sum_points(two_gens),
    builtin.bls12_381_g1_scalar_mul(2, g1),
  )
}

// -- Data boundary ----------------------------------------------------------

test record_field_roundtrip() {
  let bag = PointBag { points: [g1, g1], label: "gens" }
  let d: Data = bag
  expect back: PointBag = d
  builtin.bls12_381_g1_equal(
    sum_points(back.points),
    builtin.bls12_381_g1_scalar_mul(2, g1),
  ) && back.label == "gens"
}

test data_cast_roundtrip() {
  let pts = [g1, builtin.bls12_381_g1_scalar_mul(4, g1)]
  let d: Data = pts
  expect back: List<G1Element> = d
  builtin.bls12_381_g1_equal(
    sum_points(back),
    builtin.bls12_381_g1_scalar_mul(5, g1),
  )
}

test soft_cast_takes_else_branch() {
  let not_a_g1_list: Data = [#"cafe", #"f00d"]
  if not_a_g1_list is List<Int> {
    False
  } else {
    True
  }
}

test soft_cast_wrong_shape_g1() {
  // 42 is an integer, not a bytearray: the element-wise soft cast must
  // branch to `else` rather than fail.
  let d: Data = [42]
  if d is List<G1Element> {
    False
  } else {
    True
  }
}

test tuple_with_g1_list() {
  let pair = (two_gens, 42)
  let (pts, n) = pair
  n == 42 && builtin.bls12_381_g1_equal(
    sum_points(pts),
    builtin.bls12_381_g1_scalar_mul(2, g1),
  )
}

// -- equality ---------------------------------------------------------------

test list_equality() {
  let a = [g1, builtin.bls12_381_g1_scalar_mul(3, g1)]
  let b = [g1, builtin.bls12_381_g1_add(g1, builtin.bls12_381_g1_scalar_mul(2, g1))]
  let c = [g1]
  a == b && a != c && [g2, g2] == [g2, g2]
}

// -- msm still works over both shapes ---------------------------------------

test msm_over_raw_lists() {
  builtin.bls12_381_g1_multi_scalar_mul([2, 3], two_gens) == builtin.bls12_381_g1_scalar_mul(
    5,
    g1,
  ) && builtin.bls12_381_g2_multi_scalar_mul([7], [g2]) == builtin.bls12_381_g2_scalar_mul(
    7,
    g2,
  )
}

// -- generic fold with a tuple accumulator carrying a G1 list ---------------
// Each iteration crosses the data boundary (tuple), exercising both
// element-wise conversion folds under a monomorphized generic function.

fn my_foldl(xs: List<a>, acc: b, f: fn(a, b) -> b) -> b {
  when xs is {
    [] -> acc
    [x, ..rest] -> my_foldl(rest, f(x, acc), f)
  }
}

test tuple_accumulator_roundtrips() {
  let (scalars, points) =
    my_foldl(
      [3, 2, 1],
      ([], []),
      fn(k, acc) {
        let (ss, ps) = acc
        ([k, ..ss], [g1, ..ps])
      },
    )
  builtin.bls12_381_g1_multi_scalar_mul(scalars, points) == builtin.bls12_381_g1_scalar_mul(
    6,
    g1,
  )
}
