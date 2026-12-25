#!/bin/zsh
# Draws every picture of every character once (small size) and reports any that is cut off, empty or slow. Keeps nothing.
zmodload zsh/datetime; cd "${0:A:h}/.."; T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT; bad=0
for k in ${@:-$(grep -o 'Who("[^"]*", "[a-z]*"' src/Sheet.swift | sed 's/.*, "//; s/"//')}; do a=$EPOCHREALTIME; r=$(build/painter $k ${PX:-1.215} $T/x.cat | tail -1); b=$EPOCHREALTIME; [[ $r == done* ]] || { bad=$((bad+1)); r="FAILED: $r"; }; printf '%-12s %4.1f s  %s\n' $k $((b-a)) "$r"; done; echo "$bad failed"; exit $((bad>0))
