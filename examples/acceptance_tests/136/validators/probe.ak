use modq.{add, mul}

validator probe {
  spend(_datum: Option<Data>, redeemer: List<Int>, _utxo: Data, _self: Data) {
    when redeemer is {
      [a, b, c, d] -> {
        let x1 = mul(a, b)
        let x2 = mul(c, d)
        let x3 = add(x1, x2)
        let x4 = mul(x3, a)
        let x5 = add(x4, b)
        let x6 = mul(x5, c)
        let x7 = add(x6, d)
        mul(add(x7, x1), x2) != 0
      }
      _ -> False
    }
  }

  else(_) {
    fail
  }
}
