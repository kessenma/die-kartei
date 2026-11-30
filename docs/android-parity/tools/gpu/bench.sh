#!/bin/bash
# Spike 0.5 bench on the Pixel: CPU (Vulkan library moved aside, as the app is built today) vs
# Vulkan full offload, Gemma 4 E2B Q4_K_M, screen on or off. Usage: bench.sh on|off
A="$HOME/Library/Android/sdk/platform-tools/adb -s 64141JEBF06808"
SCREEN=${1:-on}
run() {  # label, extra args
  $A shell "cd /data/local/tmp/vk && LD_LIBRARY_PATH=. timeout 900 ./llama-bench -m ../e2b.gguf -t 4 -p 512 -n 64 -r 2 $2 2>/dev/null" \
    | grep "gemma" | sed "s/^/$SCREEN $1 /"
}
if [ "$SCREEN" = off ]; then $A shell input keyevent KEYCODE_SLEEP; sleep 5; fi
$A shell "cd /data/local/tmp/vk && mkdir -p off && mv libggml-vulkan.so off/ 2>/dev/null"
run cpu ""
sleep 30
$A shell "cd /data/local/tmp/vk && mv off/libggml-vulkan.so . 2>/dev/null"
run gpu "-ngl 99"
$A shell "dumpsys thermalservice | grep -m3 -i 'Thermal Status\|mStatus'"
