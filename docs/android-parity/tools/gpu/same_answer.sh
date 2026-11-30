#!/bin/bash
# Spike 0.5: the same greedy answer on CPU and on the GPU (Gemma 4 E2B, chat template).
A="$HOME/Library/Android/sdk/platform-tools/adb -s 64141JEBF06808"
P='Korrigiere den Satz und erkläre kurz: Ich habe gestern den Kuchen abholen.'
for ngl in 0 99; do
  if [ $ngl = 0 ]; then $A shell "cd /data/local/tmp/vk && mv libggml-vulkan.so off/ 2>/dev/null"
  else $A shell "cd /data/local/tmp/vk && mv off/libggml-vulkan.so . 2>/dev/null"; fi
  echo "== ngl $ngl"
  $A shell "cd /data/local/tmp/vk && LD_LIBRARY_PATH=. timeout 300 ./llama-completion -m ../e2b.gguf -ngl $ngl -t 4 -c 2048 --temp 0 -n 60 --jinja -cnv -st -p '$P' > /data/local/tmp/out_$ngl.txt 2>/data/local/tmp/err_$ngl.txt; echo exit \$?"
  $A shell cat /data/local/tmp/out_$ngl.txt | tail -8
  $A shell "grep -E 'eval time|error|failed' /data/local/tmp/err_$ngl.txt | tail -4"
done
