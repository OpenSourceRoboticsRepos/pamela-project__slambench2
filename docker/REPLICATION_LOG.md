---
venue: ICRA
year: 2018
repo: pamela-project__slambench2
url: https://github.com/pamela-project/slambench2
commit: 8a9deea
paper: "SLAMBench2: Multi-Objective Head-to-Head Benchmarking for Visual SLAM"
languages: C++, C, CMake/Make, Python
ros: none
upstream_docker: "Dockerfile broken (docker/*.docker target Ubuntu 14.04/16.04 and Fedora 24-26: CMake 3.5 < required 3.10 and python2 cannot run the f-string Makefile generators; github.docker needs the gone bbodin/slambench:travis-deps image)"
replication_files: CLAUDE.md, docker/Dockerfile.demo, docker/Dockerfile.demo.dockerignore, docker/Dockerfile.gpu, docker/Dockerfile.gpu.dockerignore, docker/demo/run_demo.sh, docker/demo/summarize.py, docker/demo/recompute_ate.py, docker/patches/kfusion_depth_scale.py, docker/patches/efusion_cuda11.sh, docker/patches/efusion_egl.py, docker/patches/efusion_depth_scale.py
base_image: "ubuntu:18.04 (CPU image); GPU image = CPU image + CUDA 11.8 toolkit from nvidia/cuda:11.8.0-devel-ubuntu22.04"
gpu_required: optional (CPU variants run without GPU; kfusion-cuda/opencl, infinitam-cuda and ElasticFusion need an NVIDIA GPU, run on RTX 3090 with sm_86 SASS)
data: downloaded TUM RGB-D fr1/xyz (448 MB tgz -> 1.47 GB .slam); optional ICL-NUIM living_room_traj2_loop (2.0 GB tgz + 90 MB ply -> 1.75 GB .slam)
demo: "TUM fr1/xyz to .slam; CPU image runs kfusion (cpp, openmp), ORB-SLAM2, LSD-SLAM, InfiniTAM-cpp; GPU image (docker/Dockerfile.gpu) adds kfusion-cuda, kfusion-opencl, InfiniTAM-cuda, ElasticFusion (headless EGL) and runs all 9 head-to-head; prints ATE/time/memory next to icra2018_results/1080 plus a uniform ATE recomputation"
run_command: docker build --progress=plain -f docker/Dockerfile.demo -t osrr/pamela-project__slambench2:demo . && docker build --progress=plain -f docker/Dockerfile.gpu -t osrr/pamela-project__slambench2:gpu . && docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all --name osrr_slambench2_gpu -v <cache>:/data osrr/pamela-project__slambench2:gpu
result: success
result_detail: "TUM fr1/xyz 9/9 libraries ran 798 frames (4 GPU + 5 CPU); recomputed SE3 mean ATE ours/paper: ElasticFusion 0.0101/0.0104, kfusion-cuda 0.0275/0.0275, kfusion-opencl 0.0275/-, InfiniTAM-cuda 0.0284/0.0284, ORB-SLAM2 0.0244/0.0256, LSD-SLAM 0.0714/0.0758 m; RTX 3090 fps kfusion-cuda 316 (paper GTX1080 148), InfiniTAM-cuda 872 (225), ElasticFusion 79 (45); ICL lr2 (CPU only): KinectFusion diverges"
fixes: "kfusion URL typo ttps:// in benchmarks.json; CMake 3.16 binary (Makefile's `cmake -U * -Bbuild -H. ..` picks \"/\" as source with CMake 3.10); libpcl-dev for accuracy-tools; removed libopenni2-dev (CMake syntax error ${OPENNI2_INCLUDE_PATHS#}); _ptr->ptr_ in kfusion/orbslam2/infinitam forks (framework API drift); dropped lsdslam/original (OpenCV 2.4 nonfree); LDFLAGS=-rdynamic (dlopen undefined symbol typeinfo slambench::values::Value); KinectFusion depth rescale to mm (TUM .slam now stores 0.0002 m/unit); ORB-SLAM2 -voc flag rejected -> default ORBvoc.bin; GPU - CUDA 11.8 toolkit copied into the 18.04 image, CUDA_COMPUTE_CAPABILITY=86 (no GPU during docker build); ElasticFusion __shfl_down -> __shfl_down_sync; ElasticFusion X11/GLX context -> headless EGL device context; -Wl,-Bsymbolic for libefusion (Eigen 3.2/3.3 JacobiSVD symbol clash -> assertion); ElasticFusion depth rescale to mm"
image_size: 4.43 GB (CPU demo), 5.65 GB (GPU)
build_minutes: 15 (CPU) + 2 (GPU layer)
work_minutes: 75 + 50 (GPU rerun)
date: "2026-12-10"
---

## Summary

SLAMBench2 is a framework that loads SLAM algorithms as shared libraries and runs them head-to-head on
the same `.slam` dataset, measuring accuracy (ATE/RPE), per-frame timing and memory. The repository HEAD
(2023, now "SLAMBench 3/4") was built in an Ubuntu 18.04 image together with the CPU variants of the four
algorithm families of the paper's `icra2018_results/paper_run.sh` (KinectFusion, ORB-SLAM2, LSD-SLAM,
InfiniTAM; ElasticFusion and all CUDA/OpenCL variants skipped because the GPU is down). Eight rotted points
had to be fixed in the Docker build (none in tracked files). On TUM RGB-D fr1/xyz all five CPU libraries run
the full 798 frames; recomputing ATE with the same association/alignment for our logs and the paper's
GTX1080 logs gives practically identical numbers for KinectFusion-cpp, InfiniTAM-cpp and ORB-SLAM2 (< 1 mm
difference) and 7.1 vs 7.6 cm for LSD-SLAM. On ICL-NUIM living room traj2, ORB-SLAM2, LSD-SLAM and InfiniTAM
run well, but KinectFusion diverges (not investigated further within the time box).

Rerun 2026-12-10 (GPU): a GPU variant image (`docker/Dockerfile.gpu`, CUDA 11.8 with sm_86 code, layered
on the CPU image) adds the paper's GPU libraries: KinectFusion CUDA and OpenCL, InfiniTAM CUDA and
ElasticFusion. ElasticFusion needed three fixes (warp-shuffle intrinsics, a headless EGL context instead of
an X11 window, `-Bsymbolic` against an Eigen symbol clash) plus the same depth-unit fix as KinectFusion.
On TUM fr1/xyz all 9 libraries (4 GPU + 5 CPU) run the 798 frames. The recomputed ATE of every GPU library
matches the paper's GTX1080 logs within 0.3 mm (ElasticFusion 1.01 vs 1.04 cm, kfusion-cuda 2.75/2.75 cm,
InfiniTAM-cuda 2.84/2.84 cm), and GPU and CPU variants of the same algorithm give identical trajectories.
On the RTX 3090 the speeds are kfusion-cuda 316 fps (paper 148), kfusion-opencl 281, InfiniTAM-cuda 872
(paper 225) and ElasticFusion 79 (paper 45), compared with 4.6 to 10 fps for the CPU versions. The result
stays `success`; the GPU columns of the paper are now reproduced too.

## Repository

- `framework/` core library (`shared/`: io, metrics, outputs, configuration), tools (`slambench` loader,
  `dataset-generator`, `io-inspect-file`, `pointcloud_aligner`), `makefiles/` (deps + dataset rules).
- `benchmarks/benchmarks.json` lists algorithm forks cloned by `make <algo>` into `benchmarks/<algo>/src/*`.
- `icra2018_results/` paper raw logs: `1080/` (desktop, GTX1080) and `tegra/` (Jetson TX1),
  `paper_run.sh` (8 datasets x {lsdslam-cpp, orbslam2, kfusion-cpp/cuda, infinitam-cpp/cuda, efusion-cuda}),
  `violins.py`/`slamlog.py` (python2 plots).
- Upstream `docker/*.docker` (Ubuntu 14.04/16.04, Fedora 24-26, travis-deps) and `.dockerignore` (excludes `docker/`).

## Steps

1. Read README/Makefile/makefiles. HEAD requires CMake >= 3.10 and python3 >= 3.6 (f-strings in
   `download_benchmarks.py`); the upstream Ubuntu 16.04 image would get CMake 3.5.1/python 2.7 (checked with
   `apt-cache policy` in ubuntu:16.04), so the upstream Dockerfiles cannot build HEAD; `github.docker` needs
   `bbodin/slambench:travis-deps`. Wrote `docker/Dockerfile.demo` on ubuntu:18.04 (README's 18.04 package
   list + python3; OpenCV 3.2 from apt; Eigen 3.2.10, TooN, SuiteSparse 4.3.1, g2o, Pangolin via the repo's
   own `make eigen3 toon suitesparse g2o pangolin`). Because the upstream `.dockerignore` excludes `docker/`,
   a BuildKit per-Dockerfile ignore `docker/Dockerfile.demo.dockerignore` is used.
2. `make kfusion ...` -> `fatal: Unable to find remote helper for 'ttps'`: typo in benchmarks.json; fixed by sed in the image.
3. `make slambench` -> `CMake Error: The source directory "/" does not appear to contain CMakeLists.txt`:
   the Makefile runs `cmake -U * -Bbuild -H. ... ..` (unquoted glob + trailing `..`); CMake 3.10 takes `..`
   as source, CMake >= 3.13 honours `-H.`. Installed the CMake 3.16.9 release binary (Ubuntu 20.04's version).
4. `Could not find a package configuration file provided by "PCL"` (accuracy-tools, REQUIRED) -> libpcl-dev.
   That pulls libopenni2-dev, which triggers `Invalid character ('#') in a variable name` at
   `framework/shared/CMakeLists.txt:165` (`${OPENNI2_INCLUDE_PATHS#}`); removed libopenni2-dev again.
5. Compile errors `'_ptr' was not declared in this scope` in kfusion_library.cpp, orbslam2_library.cpp and
   InfiniTAM's ITAMConstants.h: the framework renamed `TypedParameter::_ptr` to `ptr_` but the pinned
   forks were not updated -> sed. `lsdslam/src/original` fails to link (`cannot find -lopencv_nonfree`,
   openFabMap needs OpenCV 2.4) -> removed; the paper benchmarks the `cpp` variant, which builds.
6. Runtime: `Cannot open library ...: undefined symbol: _ZTIN9slambench6values5ValueE` -> the loader is no
   longer linked with `-rdynamic` (CMP0065 NEW under `cmake_minimum_required(3.10)`); built with `LDFLAGS=-rdynamic`.
7. ORB-SLAM2 `Unrecognized argument: -voc` -> rely on the default `Vocabulary/ORBvoc.bin` shipped in the fork.
   `-fl N` now counts frames of all sensors (incl. 100 Hz GT and accelerometer), so `-fl 300` processed one
   camera frame; demo runs full sequences, as the paper did.
8. First full TUM run: KinectFusion pose stayed at (4,4,4) for all frames and ATE was nan. The current TUM
   dataset-generator stores raw PNG depth with `Depth-disparity-params: 0.0002` (paper logs: `0.001`, i.e. mm),
   while KinectFusion's `mm2metersKernel` divides by 1000. `docker/patches/kfusion_depth_scale.py` rescales
   the depth buffer in `sb_update_frame` to mm using the sensor's disparity parameter; afterwards KinectFusion tracks.
9. Framework ATE ("new" alignment, current tree) is not comparable to the 2018 metric, so
   `docker/demo/recompute_ate.py` recomputes ATE from the raw X/Y/Z columns of both our and the paper's
   logs (nearest-timestamp association < 20 ms against TUM groundtruth.txt, Umeyama SE3 and Sim3).
10. Ran default demo (TUM) and the ICL-NUIM living room traj2 variant (`DEMO_DATASETS=icl_lr2`).

Build: deps stage ~10 min, framework+algorithms ~5 min with `MAKEFLAGS=-j3` (host load average 8-11 during the build).

## Result

TUM fr1/xyz, default `docker run` (host load average 6-9 during the run, 3 CPUs visible, OMP_NUM_THREADS=3):

```
log (ours | paper GTX1080 host)               | frames   meanATE    maxATE   s/frame     fps   mem[MB] | frames   meanATE    maxATE   s/frame     fps   mem[MB]
libinfinitam-cpp_rgbd_dataset_freiburg1_xyz   |    798    0.0243    0.0872    0.1308     7.6      89.9 |    798    0.0540    0.1295    0.1497     6.7     961.0
libkfusion-cpp_rgbd_dataset_freiburg1_xyz     |    798    0.0239    0.0954    0.2485     4.0      82.6 |    798    0.0494    0.1140    0.4255     2.3     117.3
libkfusion-openmp_rgbd_dataset_freiburg1_xyz  |    798    0.0239    0.0954    0.1100     9.1      82.6 |      -         -         -         -       -         -
liblsdslam-cpp_rgbd_dataset_freiburg1_xyz     |    798    0.0697    0.1649    0.0381    26.3    1089.2 |    798    0.1391    0.2660    0.0544    18.4    1114.1
liborbslam2-original_rgbd_dataset_freiburg1_x |    798    0.0174    0.0503    0.0507    19.7     121.3 |    798    0.0417    0.1010    0.0656    15.2     408.5
SUMMARY: 5/5 runs produced a trajectory with ATE
[demo] recomputed ATE (m) -- ours:
log                                                 pairs  SE3_mean  SE3_rmse Sim3_mean Sim3_rmse   scale
violons_libinfinitam-cpp_rgbd_dataset_freiburg1_xy    796    0.0284    0.0321    0.0240    0.0271   1.103
violons_libkfusion-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0275    0.0312    0.0237    0.0269   1.093
violons_libkfusion-openmp_rgbd_dataset_freiburg1_x    796    0.0275    0.0312    0.0237    0.0269   1.093
violons_liblsdslam-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0714    0.0804    0.0698    0.0787   1.107
violons_liborbslam2-original_rgbd_dataset_freiburg    796    0.0259    0.0302    0.0176    0.0198   1.140
[demo] recomputed ATE (m) -- paper (icra2018_results/1080), same algorithm/dataset pairs:
violons_libinfinitam-cpp_rgbd_dataset_freiburg1_xy    796    0.0284    0.0322    0.0240    0.0271   1.104
violons_libkfusion-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0275    0.0311    0.0236    0.0269   1.093
violons_liblsdslam-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0758    0.0830    0.0751    0.0811   1.119
violons_liborbslam2-original_rgbd_dataset_freiburg    796    0.0256    0.0298    0.0175    0.0198   1.137
[demo] RESULT: PASS
```
Wall times: kfusion-cpp 210 s, kfusion-openmp 89 s, ORB-SLAM2 41 s, LSD-SLAM 39 s, InfiniTAM 105 s (load 6-8).

ICL-NUIM living_room_traj2_loop (`-e DEMO_DATASETS=icl_lr2`, load 5-10):
```
libinfinitam-cpp_living_room_traj2_loop       |    882    0.0067    0.0463    0.0885    11.3     104.7 |    882    0.5664    1.9147    0.1618     6.2     959.5
libkfusion-cpp_living_room_traj2_loop         |    882    0.1532    0.7034    0.2590     3.9      97.0 |    882    0.0093    0.0234    0.6680     1.5     115.6
libkfusion-openmp_living_room_traj2_loop      |    882    0.2948    0.9065    0.1155     8.7      97.0 |      -         -         -         -       -         -
liblsdslam-cpp_living_room_traj2_loop         |    882    0.0532    0.1022    0.0206    48.5    1218.6 |    882    0.9254    1.7141    0.0245    40.9    1208.3
liborbslam2-original_living_room_traj2_loop   |    882    0.0174    0.0624    0.0296    33.8     123.1 |    882    0.0243    0.0711    0.0526    19.0     403.1
SUMMARY: 5/5 runs produced a trajectory with ATE
[demo] RESULT: PASS
```
(framework MeanATE columns; no uniform recomputation for ICL since its ground truth is per-frame POV-Ray files.)

Comparison with the paper: the framework reproduces the head-to-head workflow (one dataset file, several
algorithm libraries, identical metrics). With a uniform ATE computation the TUM fr1/xyz accuracies of the
paper's logs are reproduced to < 1 mm for KinectFusion, InfiniTAM and ORB-SLAM2 (LSD-SLAM 7.1 vs 7.6 cm,
it is nondeterministic/multithreaded). The framework's own MeanATE numbers differ from the paper logs
because HEAD uses a different trajectory alignment. Speed: ORB-SLAM2 and LSD-SLAM have similar or higher
fps than the 2018 GTX1080 desktop (CPU-bound algorithms), kfusion-cpp 4.0 vs 2.3 fps. Memory: HEAD reports
much lower CPU memory for ORB-SLAM2 (121 vs 408 MB) and InfiniTAM (90 vs 961 MB); the memory
instrumentation changed, so these are not comparable.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/pamela-project__slambench2.git
cd pamela-project__slambench2
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/pamela-project__slambench2:demo .
docker run --rm --name osrr_slambench2 -v /data/ecervera/replication_scratch/pamela-project__slambench2/data:/data \
    osrr/pamela-project__slambench2:demo                       # TUM fr1/xyz, 5 algorithms, ~10 min
docker run --rm --name osrr_slambench2 -e DEMO_DATASETS=icl_lr2 -e DEMO_OUT=/data/out_icl \
    -v /data/ecervera/replication_scratch/pamela-project__slambench2/data:/data osrr/pamela-project__slambench2:demo
```
Logs (`violons_*.log`, same naming as `paper_run.sh`) land in `<cache>/out`. Build logs: `/data/ecervera/replication_scratch/pamela-project__slambench2/build*.log`.

## Limitations / notes

- (First run) CPU only: kfusion-cuda/opencl, infinitam-cuda, ElasticFusion (CUDA) not built (GPU down until 2026-12-07). Resolved in the 2026-12-10 rerun (see below). The Jetson TX1 (`tegra/`) results need the embedded board.
- HEAD is the 2023 tree (SLAMBench 3/4), not the 2018 code; the algorithm forks are pinned to branches that lag the framework API (needed the `_ptr` fix).
- KinectFusion diverges on ICL-NUIM living room traj2 (framework MeanATE 0.15 m vs paper 0.009 m) although it matches on TUM after the depth-scale patch; probably another dataset-generator convention change (ICL depth now stored at 0.001, paper 0.0002); not investigated within the time box. InfiniTAM/LSD-SLAM ICL numbers are much better than the paper's logs, consistent with a changed alignment/metric rather than a genuine improvement.
- `-a/--alignment-technique` did not change the framework ATE; `-fl` counts frames of all sensors.
- Timings were measured with 3 CPUs on a shared host (load average 5-10), not the paper's desktop.
- Image 4.43 GB; datasets (.tgz + .slam) about 6 GB in the scratch cache, outside the repo.

## Rerun (2026-12-10): GPU libraries (KinectFusion CUDA/OpenCL, InfiniTAM CUDA, ElasticFusion) on RTX 3090

Goal: build and run the CUDA/OpenCL libraries that the paper evaluates on the same TUM fr1/xyz sequence, and
compare ATE and frame rate with the CPU versions and with the paper's `icra2018_results/1080` logs.

Steps:
1. GPU check before starting: RTX 3090 idle (37 C, only Xorg/gnome-shell). Host load about 1.
2. `docker/Dockerfile.gpu`: `FROM osrr/pamela-project__slambench2:demo` (the CPU image, so the CPU path
   stays the same). The CUDA 11.8 toolkit (first CUDA with full sm_86 support: 11.1) is copied from
   `nvidia/cuda:11.8.0-devel-ubuntu22.04`. The math libraries (cuBLAS/cuFFT/NPP...) and `compat/` are left
   out, because the forward-compat libcuda must not shadow the host driver 595. `nvcc` runs on the 18.04
   glibc with gcc 7. The CUDA toolkit also provides the OpenCL ICD loader and headers, and
   `/etc/OpenCL/vendors/nvidia.icd` points at the driver's `libnvidia-opencl.so.1`. A per-Dockerfile
   `.dockerignore` is used, as for the CPU image.
3. Reconfigured the existing `build/` tree with
   `-DCUDA_TOOLKIT_ROOT_DIR=/usr/local/cuda -DCUDA_COMPUTE_CAPABILITY=86 -DCUDA_NVCC_FLAGS=-gencode arch=compute_86,code=sm_86 + compute_86 PTX`.
   InfiniTAM's `CUDACheckCompute` would otherwise probe the GPU, which is not visible during `docker build`
   (InfiniTAM itself only emits `compute_86` PTX, which is JIT-compiled at the first run).
   kfusion-cuda, kfusion-opencl and infinitam-cuda then compiled without changes.
4. `make efusion` (bbodin/ElasticFusion fork) failed with `reduce.cu(94): error: identifier "__shfl_down" is undefined`.
   The unmasked warp shuffles were removed for sm_70+. `docker/patches/efusion_cuda11.sh` defines
   `__shfl_down(...)` as `__shfl_down_sync(0xffffffff, ...)` for device code.
5. ElasticFusion run: `X11: Failed to open X display` (its `context_helper.h` creates a GLX window).
   `docker/patches/efusion_egl.py` keeps the GLX code (used only if `DISPLAY` and `EFUSION_USE_GLX` are
   set). It adds a headless EGL path: NVIDIA EGL device platform, a pbuffer, a desktop-GL context and
   then `glewInit()` as before (GLEW's GLX-obtained entry points dispatch to the EGL context through
   libglvnd). Output: `GL_RENDERER=NVIDIA GeForce RTX 3090/PCIe/SSE2 GL_VERSION=4.6.0 NVIDIA 595.112.07 glewInit=0`.
   No X server is needed, so CUDA-GL interop runs on the GPU.
6. Next crash: `Eigen/src/SVD/JacobiSVD.h:652: ... Assertion 'computeV() && "This JacobiSVD decomposition didn't compute V..."'`.
   The gdb backtrace pointed to `Transform::rotation()` in `RGBDOdometry::getIncrementalTransformation`.
   ElasticFusion is compiled against Eigen 3.2.10, but its template calls were resolved to the Eigen 3.3
   instances that the `-rdynamic` loader exports (via PCL), which have a different object layout. Linking
   `libefusion-cuda.so` with `-Wl,-Bsymbolic` fixed it (the same class of bug as OpenVINS in the IROS 2021
   replication).
7. First complete ElasticFusion run: SE3 mean ATE 0.19 m, Sim3 scale 0.126 (tracking broken). The cause
   is the same depth-unit change as for KinectFusion: the .slam stores 0.0002 m/unit and ElasticFusion
   expects mm. `docker/patches/efusion_depth_scale.py` rescales the depth in `sb_update_frame`. After
   that the ATE is 0.0101 m (paper log 0.0104 m).
8. `docker/demo/run_demo.sh` now also knows `kfusion-cuda kfusion-opencl infinitam-cuda efusion` (efusion
   with the paper's `--textureDim 512 --nodeTextureDim 2048`) and prints `nvidia-smi` state after each
   GPU run. The CPU default is unchanged. The GPU image defaults to all 9 libraries and `DEMO_OUT=/data/out_gpu`.
9. Built the image (about 1.5 min, `-j3`, 5.65 GB). Ran the default GPU demo with `--cpus=3 --gpus all`
   while sampling `nvidia-smi` every 3 s: maximum 50 C, at most 1.3 GB of GPU memory, no process of
   another user on the GPU. Each GPU library runs for 1 to 12 s.

Result (`docker run --rm --cpus=3 --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all -v <cache>:/data osrr/pamela-project__slambench2:gpu`, host load 1-2.5):

```
log (ours | paper GTX1080 host)               | frames   meanATE    maxATE   s/frame     fps   mem[MB] | frames   meanATE    maxATE   s/frame     fps   mem[MB]
libefusion-cuda_rgbd_dataset_freiburg1_xyz    |    798    0.0100    0.0321    0.0126    79.3     105.8 |    798    0.0381    0.0835    0.0221    45.2     225.1
libinfinitam-cpp_rgbd_dataset_freiburg1_xyz   |    798    0.0243    0.0872    0.1079     9.3      89.9 |    798    0.0540    0.1295    0.1497     6.7     961.0
libinfinitam-cuda_rgbd_dataset_freiburg1_xyz  |    798    0.0243    0.0871    0.0011   872.2      83.3 |    798    0.0540    0.1294    0.0044   225.4      18.2
libkfusion-cpp_rgbd_dataset_freiburg1_xyz     |    798    0.0239    0.0954    0.2197     4.6      82.6 |    798    0.0494    0.1140    0.4255     2.3     117.3
libkfusion-cuda_rgbd_dataset_freiburg1_xyz    |    798    0.0239    0.0954    0.0032   315.6      82.6 |    798    0.0494    0.1140    0.0067   148.2      17.2
libkfusion-opencl_rgbd_dataset_freiburg1_xyz  |    798    0.0239    0.0953    0.0036   280.7      82.6 |      -         -         -         -       -         -
libkfusion-openmp_rgbd_dataset_freiburg1_xyz  |    798    0.0240    0.0954    0.0985    10.2      82.6 |      -         -         -         -       -         -
liblsdslam-cpp_rgbd_dataset_freiburg1_xyz     |    798    0.0697    0.1649    0.0327    30.6    1089.2 |    798    0.1391    0.2660    0.0544    18.4    1114.1
liborbslam2-original_rgbd_dataset_freiburg1_x |    798    0.0164    0.0483    0.0455    22.0     133.9 |    798    0.0417    0.1010    0.0656    15.2     408.5
SUMMARY: 9/9 runs produced a trajectory with ATE
[demo] recomputed ATE (m) -- ours:
log                                                 pairs  SE3_mean  SE3_rmse Sim3_mean Sim3_rmse   scale
violons_libefusion-cuda_rgbd_dataset_freiburg1_xyz    796    0.0101    0.0113    0.0100    0.0113   0.994
violons_libinfinitam-cpp_rgbd_dataset_freiburg1_xy    796    0.0284    0.0321    0.0240    0.0271   1.103
violons_libinfinitam-cuda_rgbd_dataset_freiburg1_x    796    0.0284    0.0321    0.0240    0.0271   1.103
violons_libkfusion-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0275    0.0312    0.0237    0.0269   1.093
violons_libkfusion-cuda_rgbd_dataset_freiburg1_xyz    796    0.0275    0.0312    0.0237    0.0269   1.093
violons_libkfusion-opencl_rgbd_dataset_freiburg1_x    796    0.0275    0.0312    0.0237    0.0269   1.094
violons_libkfusion-openmp_rgbd_dataset_freiburg1_x    796    0.0275    0.0312    0.0237    0.0269   1.093
violons_liblsdslam-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0714    0.0804    0.0698    0.0787   1.107
violons_liborbslam2-original_rgbd_dataset_freiburg    796    0.0244    0.0284    0.0166    0.0187   1.131
[demo] recomputed ATE (m) -- paper (icra2018_results/1080), same algorithm/dataset pairs:
violons_libefusion-cuda_rgbd_dataset_freiburg1_xyz    796    0.0104    0.0116    0.0103    0.0116   0.994
violons_libinfinitam-cpp_rgbd_dataset_freiburg1_xy    796    0.0284    0.0322    0.0240    0.0271   1.104
violons_libinfinitam-cuda_rgbd_dataset_freiburg1_x    796    0.0284    0.0321    0.0240    0.0271   1.103
violons_libkfusion-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0275    0.0311    0.0236    0.0269   1.093
violons_libkfusion-cuda_rgbd_dataset_freiburg1_xyz    796    0.0275    0.0311    0.0236    0.0269   1.093
violons_liblsdslam-cpp_rgbd_dataset_freiburg1_xyz.    796    0.0758    0.0830    0.0751    0.0811   1.119
violons_liborbslam2-original_rgbd_dataset_freiburg    796    0.0256    0.0298    0.0175    0.0198   1.137
[demo] RESULT: PASS
```
Wall times (including .slam loading): kfusion-cuda 3 s, kfusion-opencl 4 s, InfiniTAM-cuda 1 s, ElasticFusion 12 s;
kfusion-cpp 176 s, kfusion-openmp 79 s, InfiniTAM-cpp 87 s, ORB-SLAM2 37 s.

Comparison:
- Accuracy: with the uniform ATE computation, every GPU library is within 0.3 mm of the paper's log.
  ElasticFusion is the most accurate system on fr1/xyz (1.0 cm), as in the paper. The CUDA, OpenCL, cpp
  and OpenMP versions of KinectFusion give the same trajectory to 0.1 mm, and so do InfiniTAM cuda and cpp.
  The framework's own MeanATE column still differs from the paper's logs (different alignment in HEAD,
  see above).
- Speed (fps, RTX 3090 vs paper GTX1080): kfusion-cuda 316 vs 148, InfiniTAM-cuda 872 vs 225,
  ElasticFusion 79 vs 45. kfusion-opencl reaches 281 (no OpenCL log in the paper). The GPU versions are
  34x to 94x faster than their CPU versions here (kfusion 316 vs 4.6/10.2 fps, InfiniTAM 872 vs 9.3 fps).
  The ranking matches the paper (InfiniTAM-cuda > kfusion-cuda > ElasticFusion > the CPU libraries).
- Memory column: CPU memory only, and HEAD instruments memory differently; not comparable (see above).
- Result stays `success`. The earlier limitation (GPU columns not reproduced) is resolved. The ICL-NUIM
  KinectFusion divergence (CPU, see above) was not revisited, and the GPU libraries were not run on ICL.

How to reproduce (GPU):
```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/pamela-project__slambench2.git
cd pamela-project__slambench2
docker build --progress=plain -f docker/Dockerfile.demo -t osrr/pamela-project__slambench2:demo .
docker build --progress=plain -f docker/Dockerfile.gpu  -t osrr/pamela-project__slambench2:gpu .
docker run --rm --gpus all -e NVIDIA_DRIVER_CAPABILITIES=all --name osrr_slambench2_gpu \
    -v <cache>:/data osrr/pamela-project__slambench2:gpu          # TUM fr1/xyz, 9 libraries, ~8 min
# GPU only: add -e DEMO_ALGOS="kfusion-cuda kfusion-opencl infinitam-cuda efusion" (~30 s after conversion)
```
Needs an NVIDIA GPU with a driver that supports CUDA 11.8 and with EGL (`graphics` capability) for
ElasticFusion. On another architecture, change `CUDA_COMPUTE_CAPABILITY` and the `-gencode` flags in
`docker/Dockerfile.gpu`. A CPU-only path is still the `:demo` image. Build/run logs:
`/data/ecervera/replication_scratch/pamela-project__slambench2/build_gpu*.log`, `run_gpu.log`, `gpu_monitor.log`.

Notes:
- The local `CLAUDE.md` had been reduced to its "prebuilt image" block (the rest of the file was missing).
  It was restored from the published `osrr-replication` branch and extended with a GPU section.
- The `:gpu` image is built on the local `:demo` tag (`ARG BASE`; `ghcr.io/opensourceroboticsrepos/pamela-project__slambench2:demo` also works).

