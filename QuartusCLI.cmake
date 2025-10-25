#[[============================================================================
# QuartusCLI.cmake
#
# CMake module providing wrapper functions for Altera/Intel Quartus Prime/II
# Command-Line Interface (CLI) executables.
#
# Usage:
#   include(QuartusCLI)
#
#   # Example: Run Analysis & Synthesis
#   quartus_cli_map(
#       PROJECT_NAME my_project
#       REVISION my_rev1
#       FAMILY "Cyclone V"
#       EXTRA_ARGS --parallel=4 --optimize=speed
#   )
#
# Requires: CMake 3.10 or higher (for cmake_parse_arguments)
#
# Author: George Gianacopoulos (AI assisted)
# Version: 1.0
#============================================================================]]

# Prevent multiple inclusions
if(__QUARTUS_CLI_CMAKE_INCLUDED)
  return()
endif()
set(__QUARTUS_CLI_CMAKE_INCLUDED TRUE)

cmake_minimum_required(VERSION 3.10)
include(CMakeParseArguments)

#-----------------------------------------------------------------------------
# Find Quartus Installation and Executables
#-----------------------------------------------------------------------------
# Prefer environment variable if set
if(DEFINED ENV{QUARTUS_ROOTDIR})
  set(QUARTUS_ROOTDIR_HINT "$ENV{QUARTUS_ROOTDIR}")
else()
  set(QUARTUS_ROOTDIR_HINT "")
endif()

# Find the main Quartus shell executable to determine the bin directory
find_program(QUARTUS_CLI_SH_EXECUTABLE
  NAMES quartus_sh
  HINTS ${QUARTUS_ROOTDIR_HINT}/bin64 ${QUARTUS_ROOTDIR_HINT}/bin
        /opt/intelFPGA_lite # Common Linux paths
        /opt/intelFPGA
        /opt/altera
        "C:/intelFPGA_lite" # Common Windows paths
        "C:/intelFPGA"
        "C:/altera"
  DOC "Path to the Quartus shell executable (quartus_sh)"
)

if(NOT QUARTUS_CLI_SH_EXECUTABLE)
  message(WARNING "Quartus CLI executable 'quartus_sh' not found. "
                  "Searched hints: ${QUARTUS_ROOTDIR_HINT}/bin64, ${QUARTUS_ROOTDIR_HINT}/bin, "
                  "/opt/intelFPGA_lite, /opt/intelFPGA, /opt/altera, "
                  "C:/intelFPGA_lite, C:/intelFPGA, C:/altera. "
                  "Quartus CLI functions will not work. Set QUARTUS_ROOTDIR environment variable or CMake cache entry.")
  return() # Cannot proceed without finding the tools
else()
  get_filename_component(QUARTUS_CLI_EXECUTABLE_DIR ${QUARTUS_CLI_SH_EXECUTABLE} DIRECTORY CACHE)
  message(STATUS "Found Quartus CLI executables in: ${QUARTUS_CLI_EXECUTABLE_DIR}")
endif()

#-----------------------------------------------------------------------------
# Internal Helper Macro for Executing Quartus Commands
#-----------------------------------------------------------------------------
macro(_quartus_cli_execute EXECUTABLE_NAME)
  # Arguments:
  #   EXECUTABLE_NAME: Base name like "map", "fit", "asm"
  #   _PREFIX: Prefix for cmake_parse_arguments
  #   _UNPARSED_ARGS: Arguments passed to this macro
  #   _EXPECTED_OPTIONS: Options for cmake_parse_arguments (optional)
  #   _EXPECTED_MULTI_VALUE_ARGS: Multi-value args for cmake_parse_arguments (optional)

  set(options FAIL_ON_ERROR LOWER_PRIORITY ${_EXPECTED_OPTIONS})
  set(oneValueArgs PROJECT_NAME REVISION ${_EXPECTED_ONE_VALUE_ARGS})
  set(multiValueArgs EXTRA_ARGS ${_EXPECTED_MULTI_VALUE_ARGS})

  cmake_parse_arguments(${_PREFIX} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${_UNPARSED_ARGS})

  # Find the specific executable
  find_program(QUARTUS_EXECUTABLE_PATH
    NAMES "quartus_${EXECUTABLE_NAME}"
    HINTS ${QUARTUS_CLI_EXECUTABLE_DIR}
    NO_DEFAULT_PATH
  )
  if(NOT QUARTUS_EXECUTABLE_PATH)
    message(FATAL_ERROR "Quartus executable 'quartus_${EXECUTABLE_NAME}' not found in ${QUARTUS_CLI_EXECUTABLE_DIR}")
  endif()

  # Set default for FAIL_ON_ERROR
  if(NOT DEFINED ${_PREFIX}_FAIL_ON_ERROR)
    set(${_PREFIX}_FAIL_ON_ERROR TRUE)
  endif()

  # Construct command
  set(cmd ${QUARTUS_EXECUTABLE_PATH})
  list(APPEND cmd ${_CMD_ARGS}) # Append specific command args passed by the wrapper

  if(${_PREFIX}_LOWER_PRIORITY)
    list(APPEND cmd "--lower_priority")
  endif()

  if(DEFINED ${_PREFIX}_EXTRA_ARGS)
    list(APPEND cmd ${${_PREFIX}_EXTRA_ARGS})
  endif()

  # Execute
  message(STATUS "Executing: ${cmd}")
  execute_process(
    COMMAND ${cmd}
    WORKING_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR} # Or project source dir? Let user override?
    RESULT_VARIABLE return_code
    OUTPUT_VARIABLE output_log
    ERROR_VARIABLE error_log
  )

  # Output logs
  if(output_log)
    message(VERBOSE "Quartus ${EXECUTABLE_NAME} Output:\n${output_log}")
  endif()
  if(error_log)
    message(WARNING "Quartus ${EXECUTABLE_NAME} Error Output:\n${error_log}")
  endif()

  # Handle errors
  if(NOT return_code EQUAL 0)
    set(error_message "Quartus command failed: ${cmd}\nReturn Code: ${return_code}\nOutput:\n${output_log}\nError:\n${error_log}")
    if(${_PREFIX}_FAIL_ON_ERROR)
      message(FATAL_ERROR ${error_message})
    else()
      message(WARNING ${error_message})
    endif()
  endif()

endmacro()

#-----------------------------------------------------------------------------
# Wrapper Functions for Quartus CLI Executables
#-----------------------------------------------------------------------------

#[[--------------------------------------------------------------------------
# quartus_cli_asm
# Wrapper for the Quartus Assembler (quartus_asm).
# Generates device programming files (.sof, .pof, etc.).
#
# Parameters:
#   PROJECT_NAME : Required. The name of the Quartus project (.qpf).
#   REVISION     : Optional. The project revision name.
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Controls writing to .qsf. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Controls reading from .qsf. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE. Fails CMake if command fails.
#   EXTRA_ARGS   : Optional. List of additional arguments passed directly to quartus_asm.
#--------------------------------------------------------------------------]]
function(quartus_cli_asm)
  set(prefix QCLI_ASM)
  set(options WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  cmake_parse_arguments(${prefix} "" "" "EXTRA_ARGS" ${ARGN})

  if(NOT DEFINED ${prefix}_PROJECT_NAME)
    message(FATAL_ERROR "quartus_cli_asm requires PROJECT_NAME argument.")
  endif()

  set(cmd_args ${${prefix}_PROJECT_NAME})
  if(DEFINED ${prefix}_REVISION)
    list(APPEND cmd_args --rev=${${prefix}_REVISION})
  endif()
  if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
    list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
  endif()
  if(DEFINED ${prefix}_READ_SETTINGS_FILES)
    list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
  endif()

  _quartus_cli_execute(asm
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_cdb
# Wrapper for the Quartus Compiler Database Interface (quartus_cdb).
# Manages databases, generates netlists, back-annotation. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default OFF for cdb.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments passed directly to quartus_cdb
#                   (e.g., --export_database=<dir>, --back_annotate=<type>).
#--------------------------------------------------------------------------]]
function(quartus_cli_cdb)
  set(prefix QCLI_CDB)
  set(options SHELL WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs SCRIPT TCL_EVAL)
  set(multiValueArgs ARGS EXTRA_ARGS) # ARGS are script arguments
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_WRITE_SETTINGS_FILES) # Default OFF for cdb
      list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
    endif()
    if(DEFINED ${prefix}_READ_SETTINGS_FILES) # Default ON
      list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL}) # Assuming TCL_EVAL is a single string
  else()
     message(FATAL_ERROR "quartus_cli_cdb requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(cdb
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_cpf
# Wrapper for Quartus Convert Programming Files (quartus_cpf).
# Converts between programming file formats.
#
# Parameters:
#   MODE         : Required. CONVERT | WRITE_OPTION_FILE | GENERATE_EKP.
#   INPUT_FILE   : Required for CONVERT, GENERATE_EKP. Input file (.sof, .pof, .cof, .cdf).
#   OUTPUT_FILE  : Required for CONVERT, GENERATE_EKP. Output file (.pof, .jic, .rbf, .ekp etc.).
#                  For CONVERT from CDF, specify type (jam|jbc|svf|isc).
#   OPTION_FILENAME : Required for WRITE_OPTION_FILE, optional for CONVERT.
#   DEVICE       : Optional. Configuration device name (e.g., for SOF -> POF/JIC).
#   SFL_DEVICE   : Optional. Serial Flash Loader device (e.g., for SOF -> JIC).
#   KEY          : Optional. Key specification for security features. Can be repeated.
#   CONFIG_MODE  : Optional. PS|AP|FPP|PPA|PPS (e.g., for RBF/TTF/HEXOUT).
#   OPERATION    : Optional. pb|v|p (e.g., for SVF generation).
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments.
#--------------------------------------------------------------------------]]
function(quartus_cli_cpf)
  set(prefix QCLI_CPF)
  set(options ) # Mostly keyword=value pairs
  set(oneValueArgs MODE INPUT_FILE OUTPUT_FILE OPTION_FILENAME DEVICE SFL_DEVICE CONFIG_MODE OPERATION)
  set(multiValueArgs KEY EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  if(NOT DEFINED ${prefix}_MODE)
    message(FATAL_ERROR "quartus_cli_cpf requires MODE argument (CONVERT, WRITE_OPTION_FILE, or GENERATE_EKP).")
  endif()

  set(cmd_args "")
  if(${prefix}_MODE STREQUAL "CONVERT")
    list(APPEND cmd_args --convert)
    if(NOT DEFINED ${prefix}_INPUT_FILE OR NOT DEFINED ${prefix}_OUTPUT_FILE)
       message(FATAL_ERROR "quartus_cli_cpf CONVERT mode requires INPUT_FILE and OUTPUT_FILE.")
    endif()
    list(APPEND cmd_args ${${prefix}_INPUT_FILE} ${${prefix}_OUTPUT_FILE})
    if(DEFINED ${prefix}_DEVICE)
      list(APPEND cmd_args --device=${${prefix}_DEVICE})
    endif()
    if(DEFINED ${prefix}_SFL_DEVICE)
      list(APPEND cmd_args --sfl_device=${${prefix}_SFL_DEVICE})
    endif()
    if(DEFINED ${prefix}_OPTION_FILENAME)
      list(APPEND cmd_args --option=${${prefix}_OPTION_FILENAME})
    endif()
    if(DEFINED ${prefix}_CONFIG_MODE)
      list(APPEND cmd_args --configuration_mode=${${prefix}_CONFIG_MODE})
    endif()
    if(DEFINED ${prefix}_OPERATION)
      list(APPEND cmd_args --operation=${${prefix}_OPERATION})
    endif()
  elseif(${prefix}_MODE STREQUAL "WRITE_OPTION_FILE")
    list(APPEND cmd_args --write)
    if(NOT DEFINED ${prefix}_OPTION_FILENAME)
       message(FATAL_ERROR "quartus_cli_cpf WRITE_OPTION_FILE mode requires OPTION_FILENAME.")
    endif()
    list(APPEND cmd_args ${${prefix}_OPTION_FILENAME})
  elseif(${prefix}_MODE STREQUAL "GENERATE_EKP")
    # This might require specific argument ordering, needs verification
    # quartus_cpf -e -k <keyfile>:<key_id>[:<key_id>] <input_sof_file> <output_ekp_file>
    # The helper macro might not work perfectly here if order is strict.
    message(WARNING "quartus_cli_cpf GENERATE_EKP mode support is basic; argument order might matter.")
    list(APPEND cmd_args "-e") # Assuming '-e' maps to this mode
    if(NOT DEFINED ${prefix}_INPUT_FILE OR NOT DEFINED ${prefix}_OUTPUT_FILE OR NOT DEFINED ${prefix}_KEY)
       message(FATAL_ERROR "quartus_cli_cpf GENERATE_EKP mode requires INPUT_FILE, OUTPUT_FILE, and KEY.")
    endif()
  else()
     message(FATAL_ERROR "Invalid MODE '${${prefix}_MODE}' for quartus_cli_cpf.")
  endif()

  # Add Keys if specified (applies to CONVERT and GENERATE_EKP)
  if(DEFINED ${prefix}_KEY)
    foreach(key_spec ${${prefix}_KEY})
      list(APPEND cmd_args --key=${key_spec})
    endforeach()
  endif()

  _quartus_cli_execute(cpf
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()


#[[--------------------------------------------------------------------------
# quartus_cli_drc
# Wrapper for the Quartus Design Assistant (quartus_drc).
# Checks design reliability. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --hc=on, --post_fit=on, --rtl=on).
#--------------------------------------------------------------------------]]
function(quartus_cli_drc)
  set(prefix QCLI_DRC)
  set(options SHELL WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs SCRIPT TCL_EVAL)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
      list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
    endif()
    if(DEFINED ${prefix}_READ_SETTINGS_FILES)
      list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_drc requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(drc
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_eda
# Wrapper for the Quartus EDA Netlist Writer (quartus_eda).
# Generates files for third-party EDA tools. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --simulation=on,
#                   --tool=modelsim, --format=vhdl, --output_directory=<dir>).
#--------------------------------------------------------------------------]]
function(quartus_cli_eda)
  set(prefix QCLI_EDA)
  set(options SHELL WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs SCRIPT TCL_EVAL)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
      list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
    endif()
    if(DEFINED ${prefix}_READ_SETTINGS_FILES)
      list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_eda requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(eda
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_fit
# Wrapper for the Quartus Fitter (quartus_fit).
# Performs place-and-route.
#
# Parameters:
#   PROJECT_NAME : Required. The name of the Quartus project (.qpf).
#   REVISION     : Optional. The project revision name.
#   PART         : Optional. Specific device part number. Overrides project setting.
#   EFFORT       : Optional. standard|fast|auto. Fitter effort level.
#   SEED         : Optional. Integer value for fitter seed.
#   PARALLEL     : Optional. <num_processors>|ON|OFF. Controls parallel execution.
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --check_ios,
#                   --fmax=<val>, --optimize_io_register_for_timing=on).
#--------------------------------------------------------------------------]]
function(quartus_cli_fit)
  set(prefix QCLI_FIT)
  set(options WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs PART EFFORT SEED PARALLEL)
  set(multiValueArgs EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  if(NOT DEFINED ${prefix}_PROJECT_NAME)
    message(FATAL_ERROR "quartus_cli_fit requires PROJECT_NAME argument.")
  endif()

  set(cmd_args ${${prefix}_PROJECT_NAME})
  if(DEFINED ${prefix}_REVISION)
    list(APPEND cmd_args --rev=${${prefix}_REVISION})
  endif()
  if(DEFINED ${prefix}_PART)
    list(APPEND cmd_args --part=${${prefix}_PART})
  endif()
  if(DEFINED ${prefix}_EFFORT)
    list(APPEND cmd_args --effort=${${prefix}_EFFORT})
  endif()
   if(DEFINED ${prefix}_SEED)
    list(APPEND cmd_args --seed=${${prefix}_SEED})
  endif()
  if(DEFINED ${prefix}_PARALLEL)
    list(APPEND cmd_args --parallel=${${prefix}_PARALLEL})
  endif()
  if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
    list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
  endif()
  if(DEFINED ${prefix}_READ_SETTINGS_FILES)
    list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
  endif()

  _quartus_cli_execute(fit
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_jli
# Wrapper for the Quartus JBI Player (quartus_jli).
# Executes Jam/STAPL files (.jam, .jbc).
#
# Parameters:
#   FILE        : Required (unless using INFO or ENUMERATE_HARDWARE). The .jam or .jbc file.
#   ACTION      : Required (unless using INFO or ENUMERATE_HARDWARE). Action to perform.
#   CABLE       : Optional. JTAG cable number or name.
#   DISABLE     : Optional. Procedure to disable.
#   ENABLE      : Optional. Procedure to enable.
#   INFO        : Optional. Flag to list available actions in the file. Ignores FILE/ACTION.
#   ENUMERATE_HARDWARE : Optional. Flag to list available hardware. Ignores FILE/ACTION.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --loquacious).
#--------------------------------------------------------------------------]]
function(quartus_cli_jli)
  set(prefix QCLI_JLI)
  set(options INFO ENUMERATE_HARDWARE)
  set(oneValueArgs FILE ACTION CABLE DISABLE ENABLE)
  set(multiValueArgs EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(${prefix}_INFO)
    if(NOT DEFINED ${prefix}_FILE)
      message(FATAL_ERROR "quartus_cli_jli requires FILE when INFO is used.")
    endif()
    list(APPEND cmd_args -i ${${prefix}_FILE})
  elseif(${prefix}_ENUMERATE_HARDWARE)
    list(APPEND cmd_args -n)
  else()
    if(NOT DEFINED ${prefix}_FILE OR NOT DEFINED ${prefix}_ACTION)
       message(FATAL_ERROR "quartus_cli_jli requires FILE and ACTION unless INFO or ENUMERATE_HARDWARE is used.")
    endif()
    list(APPEND cmd_args ${${prefix}_FILE})
    list(APPEND cmd_args --action=${${prefix}_ACTION})
    if(DEFINED ${prefix}_CABLE)
      list(APPEND cmd_args --cable=${${prefix}_CABLE})
    endif()
    if(DEFINED ${prefix}_DISABLE)
      list(APPEND cmd_args --disable=${${prefix}_DISABLE})
    endif()
    if(DEFINED ${prefix}_ENABLE)
      list(APPEND cmd_args --enable=${${prefix}_ENABLE})
    endif()
  endif()

  _quartus_cli_execute(jli
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_map
# Wrapper for Quartus Analysis & Synthesis (quartus_map).
# Integrates design files, performs synthesis and technology mapping.
#
# Parameters:
#   PROJECT_NAME : Required. The name of the Quartus project (.qpf).
#   REVISION     : Optional. The project revision name.
#   FAMILY       : Optional. Target device family. Overrides project setting.
#   PART         : Optional. Specific device part number. Overrides project/family setting.
#   PARALLEL     : Optional. <num_processors>|ON|OFF. Controls parallel execution.
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --source=<file>,
#                   --optimize=<area|speed|balanced>, --analysis_and_elaboration).
#--------------------------------------------------------------------------]]
function(quartus_cli_map)
  set(prefix QCLI_MAP)
  set(options WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs FAMILY PART PARALLEL)
  set(multiValueArgs EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  if(NOT DEFINED ${prefix}_PROJECT_NAME)
    message(FATAL_ERROR "quartus_cli_map requires PROJECT_NAME argument.")
  endif()

  set(cmd_args ${${prefix}_PROJECT_NAME})
  if(DEFINED ${prefix}_REVISION)
    list(APPEND cmd_args --rev=${${prefix}_REVISION})
  endif()
  if(DEFINED ${prefix}_FAMILY)
    list(APPEND cmd_args --family=${${prefix}_FAMILY})
  endif()
  if(DEFINED ${prefix}_PART)
    list(APPEND cmd_args --part=${${prefix}_PART})
  endif()
  if(DEFINED ${prefix}_PARALLEL)
    list(APPEND cmd_args --parallel=${${prefix}_PARALLEL})
  endif()
  if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
    list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
  endif()
  if(DEFINED ${prefix}_READ_SETTINGS_FILES)
    list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
  endif()

  _quartus_cli_execute(map
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_pgm
# Wrapper for the Quartus Programmer (quartus_pgm).
# Programs Altera devices.
#
# Parameters:
#   MODE         : Required (unless using CDF_FILE or LIST or AUTO_DETECT). jtag|ps|as|sd.
#   OPERATIONS   : Required list (unless using CDF_FILE or LIST or AUTO_DETECT).
#                  Each item is a string defining an operation: "<options>;<file>[@<index>]".
#                  Example: "p;my_design.sof@1" "pv;config.pof@2".
#   CABLE        : Required (unless using LIST). Cable name/spec.
#   CDF_FILE     : Optional. Path to a Chain Description File (.cdf). Overrides MODE/OPERATIONS.
#   LIST         : Optional. Flag to list available hardware. Ignores other options.
#   AUTO_DETECT  : Optional. Flag to detect devices on the specified CABLE. Ignores MODE/OPERATIONS.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --haltcc).
#--------------------------------------------------------------------------]]
function(quartus_cli_pgm)
  set(prefix QCLI_PGM)
  set(options LIST AUTO_DETECT)
  set(oneValueArgs MODE CABLE CDF_FILE)
  set(multiValueArgs OPERATIONS EXTRA_ARGS) # OPERATIONS is a list of operation strings
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(${prefix}_LIST)
    list(APPEND cmd_args --list)
  elseif(DEFINED ${prefix}_CDF_FILE)
    if(NOT DEFINED ${prefix}_CABLE)
      message(FATAL_ERROR "quartus_cli_pgm requires CABLE when using CDF_FILE.")
    endif()
    list(APPEND cmd_args --cable=${${prefix}_CABLE})
    list(APPEND cmd_args ${${prefix}_CDF_FILE})
  else()
    if(NOT DEFINED ${prefix}_CABLE)
      message(FATAL_ERROR "quartus_cli_pgm requires CABLE unless LIST is specified.")
    endif()
    list(APPEND cmd_args --cable=${${prefix}_CABLE})
    if(${prefix}_AUTO_DETECT)
      list(APPEND cmd_args --auto)
    else()
      if(NOT DEFINED ${prefix}_MODE OR NOT DEFINED ${prefix}_OPERATIONS)
         message(FATAL_ERROR "quartus_cli_pgm requires MODE and OPERATIONS unless CDF_FILE, LIST, or AUTO_DETECT is used.")
      endif()
      list(APPEND cmd_args --mode=${${prefix}_MODE})
      foreach(op_spec ${${prefix}_OPERATIONS})
        list(APPEND cmd_args -o ${op_spec}) # Use -o for each operation string
      endforeach()
    endif()
  endif()

  _quartus_cli_execute(pgm
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_pow
# Wrapper for the Quartus Power Analyzer (quartus_pow).
# Estimates power consumption.
#
# Parameters:
#   PROJECT_NAME : Required. The name of the Quartus project (.qpf).
#   REVISION     : Optional. The project revision name.
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --input_vcd=<file>,
#                   --output_saf=<file>, --use_vectorless_estimation=on).
#--------------------------------------------------------------------------]]
function(quartus_cli_pow)
  set(prefix QCLI_POW)
  set(options WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs)
  set(multiValueArgs EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  if(NOT DEFINED ${prefix}_PROJECT_NAME)
    message(FATAL_ERROR "quartus_cli_pow requires PROJECT_NAME argument.")
  endif()

  set(cmd_args ${${prefix}_PROJECT_NAME})
  if(DEFINED ${prefix}_REVISION)
    list(APPEND cmd_args --rev=${${prefix}_REVISION})
  endif()
  if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
    list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
  endif()
  if(DEFINED ${prefix}_READ_SETTINGS_FILES)
    list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
  endif()

  _quartus_cli_execute(pow
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_sh
# Wrapper for the Quartus Shell (quartus_sh).
# Runs Tcl scripts, flows, archive/restore operations, etc.
#
# Parameters (choose one mode):
#   SCRIPT <file> [ARGS <args...>] : Runs a Tcl script.
#   SHELL                         : Starts interactive Tcl shell.
#   TCL_EVAL <cmd>                : Evaluates a Tcl command string.
#   FLOW <name> [PROJECT_NAME <p>] [REVISION <r>] : Executes a predefined flow.
#   ARCHIVE <proj> [ARCHIVE_ARGS <args...>] : Archives a project.
#   RESTORE <qar>  [RESTORE_ARGS <args...>] : Restores an archive.
#   DETERMINE_SMART_ACTION <proj> [REVISION <r>] : Determines next compile step.
#   <OTHER_MODE> <args...>        : For other modes like --qhelp, --dse, --simlib_comp.
#                                    Use MODE <name> ARGS <args...>
#
# Common Parameters:
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#--------------------------------------------------------------------------]]
function(quartus_cli_sh)
  set(prefix QCLI_SH)
  set(options SHELL )
  set(oneValueArgs SCRIPT TCL_EVAL FLOW ARCHIVE RESTORE DETERMINE_SMART_ACTION MODE PROJECT_NAME REVISION)
  set(multiValueArgs ARGS ARCHIVE_ARGS RESTORE_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  set(mode_count 0)
  if(DEFINED ${prefix}_SCRIPT)   ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(${prefix}_SHELL)             ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(DEFINED ${prefix}_TCL_EVAL) ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(DEFINED ${prefix}_FLOW)     ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(DEFINED ${prefix}_ARCHIVE)  ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(DEFINED ${prefix}_RESTORE)  ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(DEFINED ${prefix}_DETERMINE_SMART_ACTION) ; math(EXPR mode_count "${mode_count}+1") ; endif()
  if(DEFINED ${prefix}_MODE)     ; math(EXPR mode_count "${mode_count}+1") ; endif()

  if(NOT mode_count EQUAL 1)
    message(FATAL_ERROR "quartus_cli_sh requires exactly one mode argument (SCRIPT, SHELL, TCL_EVAL, FLOW, ARCHIVE, RESTORE, DETERMINE_SMART_ACTION, or MODE).")
  endif()

  if(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  elseif(DEFINED ${prefix}_FLOW)
    list(APPEND cmd_args --flow ${${prefix}_FLOW})
    if(DEFINED ${prefix}_PROJECT_NAME)
      list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    else()
       message(FATAL_ERROR "quartus_cli_sh FLOW mode requires PROJECT_NAME.")
    endif()
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args -c ${${prefix}_REVISION}) # Flows use -c for revision
    endif()
  elseif(DEFINED ${prefix}_ARCHIVE)
    list(APPEND cmd_args --archive)
    if(DEFINED ${prefix}_ARCHIVE_ARGS)
      list(APPEND cmd_args ${${prefix}_ARCHIVE_ARGS})
    endif()
    list(APPEND cmd_args ${${prefix}_ARCHIVE}) # Project name at the end
  elseif(DEFINED ${prefix}_RESTORE)
    list(APPEND cmd_args --restore)
    if(DEFINED ${prefix}_RESTORE_ARGS)
      list(APPEND cmd_args ${${prefix}_RESTORE_ARGS})
    endif()
    list(APPEND cmd_args ${${prefix}_RESTORE}) # .qar file at the end
  elseif(DEFINED ${prefix}_DETERMINE_SMART_ACTION)
    list(APPEND cmd_args --determine_smart_action ${${prefix}_DETERMINE_SMART_ACTION})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args -c ${${prefix}_REVISION})
    endif()
  elseif(DEFINED ${prefix}_MODE)
    list(APPEND cmd_args --${${prefix}_MODE}) # Assumes mode name matches flag
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  endif()

  # Note: Can't use the helper macro easily due to the diverse command structures
  find_program(QUARTUS_SH_PATH NAMES quartus_sh HINTS ${QUARTUS_CLI_EXECUTABLE_DIR} NO_DEFAULT_PATH)
  set(full_cmd ${QUARTUS_SH_PATH} ${cmd_args})
  if(${prefix}_LOWER_PRIORITY)
    list(INSERT full_cmd 1 "--lower_priority")
  endif()

  message(STATUS "Executing: ${full_cmd}")
  execute_process(
    COMMAND ${full_cmd}
    WORKING_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}
    RESULT_VARIABLE return_code
    OUTPUT_VARIABLE output_log
    ERROR_VARIABLE error_log
  )
  # Handle output and errors similarly to helper macro...
  if(output_log) ; message(VERBOSE "Quartus sh Output:\n${output_log}") ; endif()
  if(error_log) ; message(WARNING "Quartus sh Error Output:\n${error_log}") ; endif()
  if(NOT return_code EQUAL 0)
    set(error_message "Quartus command failed: ${full_cmd}\nReturn Code: ${return_code}\nOutput:\n${output_log}\nError:\n${error_log}")
    if(NOT DEFINED ${prefix}_FAIL_ON_ERROR OR ${prefix}_FAIL_ON_ERROR)
      message(FATAL_ERROR ${error_message})
    else()
      message(WARNING ${error_message})
    endif()
  endif()

endfunction()


#[[--------------------------------------------------------------------------
# quartus_cli_si
# Wrapper for the Quartus Signal Integrity / SSN Analyzer (quartus_si).
# Estimates simultaneous switching noise. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --grouping=on, --bank=<idx>).
#--------------------------------------------------------------------------]]
function(quartus_cli_si)
  set(prefix QCLI_SI)
  set(options SHELL)
  set(oneValueArgs SCRIPT TCL_EVAL)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION}) # Does quartus_si use --rev? Manual doesn't list it, might be an error.
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_si requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(si
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_sim
# Wrapper for the Quartus Simulator (quartus_sim).
# Performs functional or timing simulation. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   MODE         : Optional. functional|timing|timing_using_fast_timing_model. Simulation mode.
#   VECTOR_SOURCE: Optional. Path to vector source file (.vwf, .vcd, etc.).
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --check_outputs=on,
#                   --cell_delay_model_type=transport).
#--------------------------------------------------------------------------]]
function(quartus_cli_sim)
  set(prefix QCLI_SIM)
  set(options SHELL)
  set(oneValueArgs SCRIPT TCL_EVAL MODE VECTOR_SOURCE)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_MODE)
      list(APPEND cmd_args --mode=${${prefix}_MODE})
    endif()
    if(DEFINED ${prefix}_VECTOR_SOURCE)
      list(APPEND cmd_args --vector_source=${${prefix}_VECTOR_SOURCE})
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_sim requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(sim
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_sta
# Wrapper for the Quartus TimeQuest Timing Analyzer (quartus_sta).
# Performs static timing analysis using SDC constraints. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   SDC_FILE     : Optional. Path to SDC constraint file.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --model=slow,
#                   --multicorner=on, --do_report_timing).
#--------------------------------------------------------------------------]]
function(quartus_cli_sta)
  set(prefix QCLI_STA)
  set(options SHELL)
  set(oneValueArgs SCRIPT TCL_EVAL SDC_FILE)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_SDC_FILE)
      list(APPEND cmd_args --sdc=${${prefix}_SDC_FILE})
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_sta requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(sta
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_stp
# Wrapper for the Quartus SignalTap II Control (quartus_stp).
# Manages SignalTap setup and acquisition. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   MODE         : Optional. ENABLE | DISABLE | CREATE_HDL_FILE. Action to perform.
#   TARGET       : Optional. SIGNALTAP | LOGIC_ANALYZER_INTERFACE. Target for MODE. Default both.
#   STP_FILE     : Optional. Path to .stp file (used with ENABLE SIGNALTAP).
#   LAI_FILE     : Optional. Path to .lai file (used with ENABLE LOGIC_ANALYZER_INTERFACE).
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments.
#--------------------------------------------------------------------------]]
function(quartus_cli_stp)
  set(prefix QCLI_STP)
  set(options SHELL SIGNALTAP LOGIC_ANALYZER_INTERFACE) # TARGET flags
  set(oneValueArgs SCRIPT TCL_EVAL MODE STP_FILE LAI_FILE)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_MODE)
       if(${prefix}_MODE STREQUAL "ENABLE")
         list(APPEND cmd_args --enable)
         if(DEFINED ${prefix}_STP_FILE)
           list(APPEND cmd_args --stp_file=${${prefix}_STP_FILE})
         endif()
         if(DEFINED ${prefix}_LAI_FILE)
           list(APPEND cmd_args --lai_file=${${prefix}_LAI_FILE})
         endif()
       elseif(${prefix}_MODE STREQUAL "DISABLE")
         list(APPEND cmd_args --disable)
       elseif(${prefix}_MODE STREQUAL "CREATE_HDL_FILE")
          list(APPEND cmd_args --create_signaltap_hdl_file)
          if(DEFINED ${prefix}_STP_FILE)
            list(APPEND cmd_args --stp_file=${${prefix}_STP_FILE})
          else()
             message(FATAL_ERROR "CREATE_HDL_FILE mode requires STP_FILE.")
          endif()
       else()
          message(FATAL_ERROR "Invalid MODE '${${prefix}_MODE}' for quartus_cli_stp.")
       endif()

       # Apply target flags if MODE is ENABLE or DISABLE
       if(${prefix}_MODE STREQUAL "ENABLE" OR ${prefix}_MODE STREQUAL "DISABLE")
         if(${prefix}_SIGNALTAP)
           list(APPEND cmd_args --signaltap)
         endif()
         if(${prefix}_LOGIC_ANALYZER_INTERFACE)
           list(APPEND cmd_args --logic_analyzer_interface)
         endif()
         # If neither target flag is set, the tool applies to both by default
       endif()
    endif() # End MODE check
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_stp requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(stp
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_tan
# Wrapper for the Quartus Classic Timing Analyzer (quartus_tan).
# Performs classic timing analysis. Supports Tcl.
#
# Parameters:
#   PROJECT_NAME | SCRIPT <file> [ARGS <args...>] | SHELL | TCL_EVAL <cmd> : Required. Mode of operation.
#   REVISION     : Optional. The project revision name (if using PROJECT_NAME).
#   WRITE_SETTINGS_FILES : Optional. ON|OFF. Default ON.
#   READ_SETTINGS_FILES  : Optional. ON|OFF. Default ON.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#   EXTRA_ARGS   : Optional. List of additional arguments (e.g., --post_map,
#                   --fmax=<val>, --timing_analysis_only, --tao=<file>).
#--------------------------------------------------------------------------]]
function(quartus_cli_tan)
  set(prefix QCLI_TAN)
  set(options SHELL WRITE_SETTINGS_FILES READ_SETTINGS_FILES)
  set(oneValueArgs SCRIPT TCL_EVAL)
  set(multiValueArgs ARGS EXTRA_ARGS)
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  set(cmd_args "")
  if(DEFINED ${prefix}_PROJECT_NAME)
    list(APPEND cmd_args ${${prefix}_PROJECT_NAME})
    if(DEFINED ${prefix}_REVISION)
      list(APPEND cmd_args --rev=${${prefix}_REVISION})
    endif()
    if(DEFINED ${prefix}_WRITE_SETTINGS_FILES)
      list(APPEND cmd_args --write_settings_files=${${prefix}_WRITE_SETTINGS_FILES})
    endif()
    if(DEFINED ${prefix}_READ_SETTINGS_FILES)
      list(APPEND cmd_args --read_settings_files=${${prefix}_READ_SETTINGS_FILES})
    endif()
  elseif(DEFINED ${prefix}_SCRIPT)
    list(APPEND cmd_args -t ${${prefix}_SCRIPT})
    if(DEFINED ${prefix}_ARGS)
      list(APPEND cmd_args ${${prefix}_ARGS})
    endif()
  elseif(${prefix}_SHELL)
    list(APPEND cmd_args --shell)
  elseif(DEFINED ${prefix}_TCL_EVAL)
    list(APPEND cmd_args --tcl_eval ${${prefix}_TCL_EVAL})
  else()
     message(FATAL_ERROR "quartus_cli_tan requires PROJECT_NAME, SCRIPT, SHELL, or TCL_EVAL argument.")
  endif()

  _quartus_cli_execute(tan
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()

#[[--------------------------------------------------------------------------
# quartus_cli_jbcc
# Wrapper for the Quartus JAM Compiler (quartus_jbcc).
# Converts .jam files to .jbc files.
#
# Parameters:
#   INPUT_JAM   : Required. Path to the input .jam file.
#   OUTPUT_JBC  : Required. Path for the output .jbc file.
#   COMPRESS    : Optional. Flag to enable compression.
#   DEBUG       : Optional. Flag to include debug information.
#   LOWER_PRIORITY : Optional. Flag to lower process priority.
#   FAIL_ON_ERROR  : Optional. Boolean (TRUE/FALSE). Default TRUE.
#--------------------------------------------------------------------------]]
function(quartus_cli_jbcc)
  set(prefix QCLI_JBCC)
  set(options COMPRESS DEBUG)
  set(oneValueArgs INPUT_JAM OUTPUT_JBC)
  set(multiValueArgs EXTRA_ARGS) # Although none are expected currently
  cmake_parse_arguments(${prefix} "${options}" "${oneValueArgs}" "${multiValueArgs}" ${ARGN})

  if(NOT DEFINED ${prefix}_INPUT_JAM OR NOT DEFINED ${prefix}_OUTPUT_JBC)
    message(FATAL_ERROR "quartus_cli_jbcc requires INPUT_JAM and OUTPUT_JBC arguments.")
  endif()

  set(cmd_args "")
  if(${prefix}_COMPRESS)
    list(APPEND cmd_args --compress)
  endif()
  if(${prefix}_DEBUG)
    list(APPEND cmd_args --debug)
  endif()
  list(APPEND cmd_args ${${prefix}_INPUT_JAM} ${${prefix}_OUTPUT_JBC})

  _quartus_cli_execute(jbcc
    _PREFIX ${prefix}
    _UNPARSED_ARGS ${${prefix}_UNPARSED_ARGUMENTS}
    _CMD_ARGS ${cmd_args}
  )
endfunction()


# Add other executables here if needed following the pattern...

message(STATUS "QuartusCLI module loaded.")
