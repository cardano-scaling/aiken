//// Serialization check: constructs and consumes a List<G1Element>,
//// including a module-constant list which the shrinker must decompose
//// into hoisted uncompress calls for flat encoding.

use aiken/builtin

const g1: G1Element =
  builtin.bls12_381_g1_uncompress(
    #"97f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb",
  )

const two_gens: List<G1Element> = [g1, g1]

validator raw_bls {
  spend(_datum: Option<Data>, scalars: List<Int>, _utxo: Data, _self: Data) {
    let pts = [g1, ..two_gens]
    expect [_a, ..rest] = pts
    builtin.bls12_381_g1_multi_scalar_mul(scalars, rest) == builtin.bls12_381_g1_scalar_mul(
      5,
      g1,
    )
  }

  else(_) {
    fail
  }
}
