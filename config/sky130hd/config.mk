
# =====================================================
# Project     : ASIC_Development
# Design      : 32-bit counter
# Technology  : SKY130HD
# Flow        : OpenROAD-flow-scripts
# =====================================================

# Project root directory
PROJECT_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../..)

# 1. Design identification
export DESIGN_NAME = counter
export DESIGN_NICKNAME = counter

# 2. Technology platform
export PLATFORM = sky130hd

# 3. RTL source files
export VERILOG_FILES = $(PROJECT_ROOT)/rtl/counter.v

# 4. Timing constraints
export SDC_FILE = $(PROJECT_ROOT)/constraints/counter.sdc

# 5. Floorplan configuration
export CORE_UTILIZATION = 50
export CORE_ASPECT_RATIO = 1.0
export CORE_MARGIN = 5

# 6. Placement configuration
export PLACE_DENSITY = 0.60

# =====================================================
# End of design configuration
# =====================================================
