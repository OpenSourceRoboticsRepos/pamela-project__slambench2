# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

SLAMBench2 (Bodin et al., ICRA 2018; the tree is now SLAMBench 3/4) is a benchmarking framework for
SLAM algorithms. It does **not** contain the SLAM algorithms themselves: each one lives in a fork that
is cloned into `benchmarks/<name>/src/<variant>` by a make target (`make kfusion`, `make orbslam2`, ...)
listed in `benchmarks/benchmarks.json`. Each algorithm is compiled into a shared library
`build/lib/lib<algo>-<variant>-library.so` that implements the C API in
`framework/shared/include/SLAMBenchAPI.h` (`sb_new_slam_configuration`, `sb_init_slam_system`,
`sb_update_frame`, `sb_process_once`, `sb_get_pose`, ...). A loader dlopens one or several of them,
feeds frames from a `.slam` dataset file and records accuracy (ATE/RPE against ground truth),
per-phase timing and memory, so different algorithms run head-to-head on identical input.

## Build

```bash
make deps                 # or individually: make eigen3 toon suitesparse g2o pangolin opencv cvd ...  (-> deps/)
make kfusion orbslam2     # clone algorithm forks (SBQUIET=1 answers the y/n prompt)
make slambench APPS=kfusion,orbslam2,lsdslam,infinitam   # cmake -Bbuild, builds framework + chosen algos
make ./benchmarks/orbslam2/src/original/Vocabulary/ORBvoc.txt   # ORB-SLAM2 vocabulary
```
Makefile fragments: `framework/makefiles/*.make` (one per dependency, pinned commits/tags),
`dataset-utils.makefile` (dataset download + conversion rules), `download_benchmarks.py` /
`download_datasets.py` (generate `benchmarks.makefile` / `datasets.makefile`; need python3 >= 3.6).
CMake requires >= 3.10 and uses the newest of C++2a/17/14/11 the compiler supports.

## Run

```bash
make datasets/TUM/freiburg1/rgbd_dataset_freiburg1_xyz.slam      # download + dataset-generator -> .slam
make datasets/ICL_NUIM/living_room_traj2_loop.slam
./build/bin/slambench -i <dataset>.slam -load build/lib/libkfusion-cpp-library.so -o run.log [-fl N] [-gui true]
./build/bin/slambench -i d.slam -load libA.so=a -load libB.so=b -a-<param> ...   # head-to-head
```
`-o` writes a tab-separated log (Properties + per-frame Statistics: AbsoluteError, MeanATE, MaxATE,
RPE_RMSE, Duration_*, CPU_Memory, X/Y/Z). Algorithm parameters are listed with `--help` after `-load`.

## Architecture

- `framework/shared/` -- core library: `io/` (sensors, frames, `.slam` serialisation), `metrics/`
  (ATE, RPE, duration, memory, power), `outputs/`, `SLAMBenchConfiguration` (CLI parameters, library
  loading, main compute loop), `SLAMBenchLibraryHelper`.
- `framework/tools/loaders/slambench_app.cpp` -> `build/bin/slambench` (headless by default, optional
  Pangolin GUI, lifelong mode). `dataset-tools/` -> `dataset-generator` (TUM, ICL-NUIM, EuRoC, ...),
  `io-inspect-file`. `accuracy-tools/` -> `pointcloud_aligner` (needs PCL).
- `benchmarks/CMakeLists.txt` -- adds `benchmarks/<app>` for each entry in `APPS`.
- `icra2018_results/` -- the paper's raw logs (`1080/` desktop GTX1080, `tegra/` Jetson TX1),
  `paper_run.sh` (how they were produced) and `violins.py`/`slamlog.py` (python2 plotting).

## Docker (replication)

Upstream `docker/*.docker` files (Ubuntu 14.04/16.04, Fedora 24-26) predate the CMake 3.10 / python3
requirement of the current tree. The replication image is `docker/Dockerfile.demo` (Ubuntu 18.04,
CPU-only: kfusion cpp/openmp/notoon, ORB-SLAM2, LSD-SLAM cpp, InfiniTAM cpp); it uses
`docker/Dockerfile.demo.dockerignore` because the upstream `.dockerignore` excludes `docker/`.

```bash
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/pamela-project__slambench2:demo .
docker run --rm --name osrr_slambench2 -v /path/to/cache:/data osrr/pamela-project__slambench2:demo
#  env: DEMO_DATASETS="tum_fr1_xyz icl_lr2"  DEMO_FRAMES=0  DEMO_ALGOS="kfusion-cpp orbslam2 ..."  DEMO_THREADS=3
```
Rot fixed inside the image only (no tracked file edited): `ttps://` typo in benchmarks.json (kfusion URL);
CMake 3.16 binary (the Makefile's `cmake -U * -Bbuild -H. ..` breaks with 3.10); libpcl-dev (+ removal of
libopenni2-dev, whose detection trips a `${VAR#}` syntax error in framework/shared/CMakeLists.txt);
`_ptr` -> `ptr_` in the kfusion/orbslam2/infinitam forks (framework API drift); lsdslam `original` dropped
(needs OpenCV 2.4 nonfree); `LDFLAGS=-rdynamic` (algorithm .so files need framework symbols exported by the
loader); `docker/patches/kfusion_depth_scale.py` (current TUM .slam stores depth at 0.0002 m/unit, KFusion
assumes mm). `slambench -fl N` counts frames of every sensor (GT, accelerometer...), not camera frames.

`docker/demo/run_demo.sh` downloads/converts the dataset into `/data`, runs each algorithm with
`build/bin/slambench -o`, then `docker/demo/summarize.py` prints meanATE / s-per-frame / memory next to
the paper's `icra2018_results/1080` logs, `docker/demo/recompute_ate.py` recomputes ATE with one
association/Umeyama alignment for both (TUM ground truth), then `[demo] RESULT: PASS|FAIL`.

GPU variant (`docker/Dockerfile.gpu`, layered on the CPU image; CUDA 11.8 toolkit copied from
`nvidia/cuda:11.8.0-devel-ubuntu22.04`, sm_86 SASS + compute_86 PTX) adds kfusion-cuda, kfusion-opencl,
infinitam-cuda and ElasticFusion (efusion-cuda). The default run executes the GPU and the CPU libraries on
TUM fr1/xyz (logs in `/data/out_gpu`):

```bash
docker build --progress=plain -f docker/Dockerfile.gpu -t osrr/pamela-project__slambench2:gpu .
docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all --name osrr_slambench2_gpu \
    -v /path/to/cache:/data osrr/pamela-project__slambench2:gpu
```
ElasticFusion patches (`docker/patches/efusion_*`): `__shfl_down` -> `__shfl_down_sync` (CUDA >= 9);
headless EGL context (NVIDIA EGL device platform) instead of the X11/GLX window of `context_helper.h`,
linked with `-Wl,-Bsymbolic` (else Eigen 3.2 `JacobiSVD` calls bind to the Eigen 3.3 instances exported
by the `-rdynamic` loader and assert); depth rescaled to mm as for kfusion. During `docker build` no GPU
is visible, so `CUDA_COMPUTE_CAPABILITY=86` is passed to skip InfiniTAM's GPU probe.

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/pamela-project__slambench2:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/pamela-project__slambench2:demo osrr/pamela-project__slambench2:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).
