#!/usr/bin/env bash
set -e

cd $(dirname "$0")

cargo run -r --quiet -- check .
cargo run -r --quiet -- build .

Q=52435875175126190479447740508185965837690552500527637822603658699938581184513

# The 32-byte modulus is used at ~10 reduction sites; the optimizer must
# hoist it into a single binding rather than copying it at every site.
JSON=$(cat plutus.json)
CODE=$(jq -r ".validators[0].compiledCode" <<< $JSON)

echo -n $CODE > probe.flat.hex

COUNT=$(cargo run -r --quiet -- uplc decode probe.flat.hex --cbor --hex | grep -oc "$Q" || true)

if [ "$COUNT" != "1" ]; then
  echo "❌ expected exactly 1 copy of the modulus, found $COUNT"
  exit 1
fi

rm -f probe.flat.hex
