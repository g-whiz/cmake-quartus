# QuartusCLI.cmake - CMake Module for Quartus Prime/II CLI

## Purpose

This CMake module provides wrapper functions for the Intel/Altera Quartus Prime/II Command-Line Interface (CLI) executables, allowing integration of Quartus tasks (synthesis, fitting, programming, etc.) directly into CMake-based build systems.

## Prerequisites

* CMake 3.10 or later.
* A valid installation of Quartus Prime or Quartus II software.

## Usage

1.  **Include the Module:** Place `QuartusCLI.cmake` in your project's CMake module path (e.g., `cmake/`) and include it in your `CMakeLists.txt`:
    ```cmake
    list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
    include(QuartusCLI)
    ```

2.  **Call Wrapper Functions:** Use the provided functions, which map directly to Quartus executables.

    ```cmake
    # Example: Run Analysis & Synthesis
    quartus_cli_map(
        PROJECT_NAME my_project
        REVISION my_rev1
        FAMILY "Cyclone V"
        PARALLEL 4 # Corresponds to --parallel=4
        EXTRA_ARGS --optimize=speed # Pass other specific flags
    )

    # Example: Run Fitter
    quartus_cli_fit(
        PROJECT_NAME my_project
        REVISION my_rev1
        SEED 1
        FAIL_ON_ERROR FALSE # Continue build even if fitter fails
    )
    ```

## Finding Quartus

The module attempts to find the Quartus executables by:
1.  Checking the `QUARTUS_ROOTDIR` environment variable.
2.  Searching common installation paths (Linux: `/opt/intelFPGA*`, `/opt/altera*`; Windows: `C:/intelFPGA*`, `C:/altera*`).

Set the `QUARTUS_ROOTDIR` environment variable or the `QUARTUS_CLI_EXECUTABLE_DIR` CMake cache variable for non-standard installations.

## Available Functions

Wrapper functions are provided for the following Quartus executables (use `quartus_cli_<name>`):

* `asm` (Assembler)
* `cdb` (Compiler Database Interface)
* `cpf` (Convert Programming File)
* `drc` (Design Rule Checker)
* `eda` (EDA Netlist Writer)
* `fit` (Fitter)
* `jli` (JBI Player)
* `map` (Analysis & Synthesis)
* `pgm` (Programmer)
* `pow` (Power Analyzer)
* `sh` (Shell - for flows, scripts, etc.)
* `si` (Signal Integrity Analyzer)
* `sim` (Simulator)
* `sta` (TimeQuest Timing Analyzer)
* `stp` (SignalTap II Control)
* `tan` (Classic Timing Analyzer)
* `jbcc` (JAM Compiler)

Consult the function definitions in `QuartusCLI.cmake` or the Quartus Scripting Manual for specific parameters.

## Common Parameters

Most functions accept common parameters:

* `PROJECT_NAME`: The Quartus project name (without extension).
* `REVISION`: The project revision name.
* `FAIL_ON_ERROR`: (Boolean, default `TRUE`) If `TRUE`, CMake stops with a fatal error if the Quartus command fails. If `FALSE`, CMake issues a warning and continues.
* `LOWER_PRIORITY`: (Flag) Runs the Quartus process with lower priority.
* `EXTRA_ARGS`: (List) A list of additional command-line arguments/options to pass directly to the executable (e.g., `EXTRA_ARGS --some-flag "some value"`).

## Error Handling

By default, functions will cause a CMake `FATAL_ERROR` if the underlying Quartus executable returns a non-zero exit code. Set `FAIL_ON_ERROR FALSE` to change this behavior to a warning. Output and error streams from the Quartus tools are captured and displayed (verbosely for output, as a warning for errors).
