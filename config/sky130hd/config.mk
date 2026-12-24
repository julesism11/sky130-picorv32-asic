
# =====================================================
# Project     : ASIC_Development
# Design      : picorv32
# Technology  : SKY130HD
# Flow        : OpenROAD-flow-scripts
# =====================================================

# Project root directory
PROJECT_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../..)

# 1. Design identification
export DESIGN_NAME = picorv32
export DESIGN_NICKNAME = picorv32

# 2. Technology platform
export PLATFORM = sky130hd

# 3. RTL source files
export VERILOG_FILES = $(PROJECT_ROOT)/rtl/picorv32.v

# 4. Timing constraints
export SDC_FILE = $(PROJECT_ROOT)/constraints/picorv32.sdc

# 5. Floorplan configuration
export CORE_UTILIZATION = 50
export CORE_ASPECT_RATIO = 1.0
export CORE_MARGIN = 5

# 6. Placement configuration
export PLACE_DENSITY = 0.60

# 7. Cell usage restrictions
export DONT_USE_CELLS += sky130_fd_sc_hd__*clk*

# =====================================================
# End of design configuration
# =====================================================
