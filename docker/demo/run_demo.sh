#!/usr/bin/env bash
# Headless SLAMBench2 head-to-head demo (CPU only), mirroring icra2018_results/paper_run.sh:
#  1. fetches the dataset archives into /data (mounted cache) if missing,
#  2. converts them to SLAMBench .slam files with build/bin/dataset-generator (via the repo Makefile),
#  3. runs each CPU algorithm with build/bin/slambench (-o log, same log names as paper_run.sh),
#  4. prints ATE / time-per-frame / memory next to the paper's icra2018_results/1080 numbers,
#  5. prints "[demo] RESULT: PASS" if every run produced a trajectory with a finite ATE.
# Env: DEMO_DATASETS [tum_fr1_xyz] (also: icl_lr2), DEMO_FRAMES [0 = all; NB: -fl counts frames of
#      every sensor incl. ground truth and accelerometer, not camera frames],
#      DEMO_ALGOS [kfusion-cpp kfusion-openmp orbslam2 lsdslam infinitam; GPU image adds kfusion-cuda
#      kfusion-opencl infinitam-cuda efusion], DEMO_THREADS [3],
#      DEMO_OUT [/data/out].
set -u
cd /slambench2
DATA=${DEMO_DATA:-/data}
OUT=${DEMO_OUT:-$DATA/out}
FRAMES=${DEMO_FRAMES:-0}
DATASETS=${DEMO_DATASETS:-tum_fr1_xyz}
ALGOS=${DEMO_ALGOS:-kfusion-cpp kfusion-openmp orbslam2 lsdslam infinitam}
export OMP_NUM_THREADS=${DEMO_THREADS:-3}
mkdir -p "$OUT" "$DATA/TUM/freiburg1" "$DATA/ICL_NUIM"
rm -f "$OUT"/violons_*.log "$OUT"/stdout_*.txt   # results of this run only
# keep the datasets (archives + generated .slam) in the mounted cache
ln -sfn "$DATA/TUM" datasets/TUM
ln -sfn "$DATA/ICL_NUIM" datasets/ICL_NUIM

fetch() { # url dest
  [ -s "$2" ] && return 0
  echo "[demo] downloading $1"
  wget -q -O "$2.part" "$1" && mv "$2.part" "$2"
}

slamfiles=()
for d in $DATASETS; do
  case $d in
    tum_fr1_xyz)
      fetch https://cvg.cit.tum.de/rgbd/dataset/freiburg1/rgbd_dataset_freiburg1_xyz.tgz \
            "$DATA/TUM/freiburg1/rgbd_dataset_freiburg1_xyz.tgz" || exit 2
      f=datasets/TUM/freiburg1/rgbd_dataset_freiburg1_xyz.slam ;;
    icl_lr2)
      fetch http://www.doc.ic.ac.uk/~ahanda/living_room_traj2_loop.tgz "$DATA/ICL_NUIM/living_room_traj2_loop.tgz" || exit 2
      fetch http://www.doc.ic.ac.uk/~ahanda/living-room.ply.tar.gz "$DATA/ICL_NUIM/living-room.ply.tar.gz" || exit 2
      f=datasets/ICL_NUIM/living_room_traj2_loop.slam ;;
    *) echo "unknown dataset $d"; exit 2 ;;
  esac
  if [ ! -s "$f" ]; then
    echo "[demo] converting $f"
    # touch so make does not try to re-download the archives
    touch "$DATA"/TUM/freiburg1/*.tgz "$DATA"/ICL_NUIM/*.tgz "$DATA"/ICL_NUIM/*.tar.gz 2>/dev/null
    make "$f" SBQUIET=1 > "$OUT/convert_$(basename "$f" .slam).log" 2>&1 || { tail -20 "$OUT/convert_$(basename "$f" .slam).log"; exit 2; }
    rm -rf "${f%.slam}.dir"
  fi
  ls -la "$f"
  slamfiles+=("$f")
done

lib_of() {
  case $1 in
    kfusion-cpp) echo "build/lib/libkfusion-cpp-library.so|" ;;
    kfusion-openmp) echo "build/lib/libkfusion-openmp-library.so|" ;;
    kfusion-notoon) echo "build/lib/libkfusion-notoon-library.so|" ;;
    orbslam2) echo "build/lib/liborbslam2-original-library.so|" ;;  # default vocabulary: Vocabulary/ORBvoc.bin (-voc is rejected by the parser)
    lsdslam) echo "build/lib/liblsdslam-cpp-library.so|" ;;
    infinitam) echo "build/lib/libinfinitam-cpp-library.so|" ;;
    # GPU variants (docker/Dockerfile.gpu); efusion arguments as in icra2018_results/paper_run.sh
    kfusion-cuda) echo "build/lib/libkfusion-cuda-library.so|" ;;
    kfusion-opencl) echo "build/lib/libkfusion-opencl-library.so|" ;;
    infinitam-cuda) echo "build/lib/libinfinitam-cuda-library.so|" ;;
    efusion) echo "build/lib/libefusion-cuda-library.so|--textureDim 512 --nodeTextureDim 2048" ;;
  esac
}

echo "[demo] host: $(nproc) cpus, load: $(cat /proc/loadavg), OMP_NUM_THREADS=$OMP_NUM_THREADS"
gpu_state() { command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi --query-gpu=name,temperature.gpu,utilization.gpu,memory.used --format=csv,noheader 2>/dev/null | sed 's/^/[demo] gpu: /'; }
gpu_state
fl=(); [ "$FRAMES" != 0 ] && fl=(-fl "$FRAMES")
fail=0
for f in "${slamfiles[@]}"; do
  dn=$(basename "$f" .slam)
  for a in $ALGOS; do
    IFS='|' read -r lib args <<< "$(lib_of "$a")"
    if [ ! -f "$lib" ]; then echo "[demo] $a: $lib missing"; fail=1; continue; fi
    ln=$(basename "$lib" -library.so)
    log="$OUT/violons_${ln}_${dn}.log"
    rm -f "$log"
    echo "[demo] running $a on $dn"
    t0=$(date +%s)
    # shellcheck disable=SC2086
    timeout 3600 ./build/bin/slambench -i "$f" -load "$lib" $args "${fl[@]}" -o "$log" > "$OUT/stdout_${ln}_${dn}.txt" 2>&1
    rc=$?
    echo "[demo]   exit=$rc wall=$(( $(date +%s) - t0 ))s load=$(cut -d' ' -f1-3 /proc/loadavg)"
    case $a in *cuda*|*opencl*|efusion) gpu_state ;; esac
    [ $rc -ne 0 ] && { tail -5 "$OUT/stdout_${ln}_${dn}.txt"; fail=1; }
  done
done

python3 /opt/demo/summarize.py "$OUT" /slambench2/icra2018_results/1080 | tee "$OUT/summary.txt"

# Uniform ATE (same association + Umeyama alignment for our logs and the paper's logs), TUM only
if [ -f "$DATA/TUM/freiburg1/rgbd_dataset_freiburg1_xyz.tgz" ] && ls "$OUT"/violons_*freiburg1_xyz.log >/dev/null 2>&1; then
  tar xzf "$DATA/TUM/freiburg1/rgbd_dataset_freiburg1_xyz.tgz" -C "$OUT" rgbd_dataset_freiburg1_xyz/groundtruth.txt
  echo "[demo] recomputed ATE (m) -- ours:"
  python3 /opt/demo/recompute_ate.py "$OUT/rgbd_dataset_freiburg1_xyz/groundtruth.txt" "$OUT"/violons_*freiburg1_xyz.log
  echo "[demo] recomputed ATE (m) -- paper (icra2018_results/1080), same algorithm/dataset pairs:"
  refs=(); for f in "$OUT"/violons_*freiburg1_xyz.log; do r=/slambench2/icra2018_results/1080/$(basename "$f"); [ -f "$r" ] && refs+=("$r"); done
  [ ${#refs[@]} -gt 0 ] && python3 /opt/demo/recompute_ate.py "$OUT/rgbd_dataset_freiburg1_xyz/groundtruth.txt" "${refs[@]}"
fi
n_ok=$(sed -n 's/^SUMMARY: \([0-9]*\)\/\([0-9]*\).*/\1 \2/p' "$OUT/summary.txt")
set -- $n_ok
if [ $fail -eq 0 ] && [ "${1:-0}" -gt 0 ] && [ "$1" = "$2" ]; then
  echo "[demo] RESULT: PASS"; exit 0
else
  echo "[demo] RESULT: FAIL"; exit 1
fi
