# =============================================================================
# de2_115_pins.tcl
# Official Terasic DE2-115 (Cyclone IV E EP4CE115F29C7) Pin Assignments
# 67 physical I/O pins: CLOCK_50, KEY[3:0], SW[9:0], LEDR[9:0], HEX0..HEX5
# =============================================================================

# --- CLOCK (50 MHz) ---
set_location_assignment PIN_Y2   -to CLOCK_50
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to CLOCK_50

# --- PUSH BUTTONS (KEY[3:0], active-low, 2.5V default on DE2-115) ---
set_location_assignment PIN_M23  -to KEY[0]
set_location_assignment PIN_M21  -to KEY[1]
set_location_assignment PIN_N21  -to KEY[2]
set_location_assignment PIN_R24  -to KEY[3]
foreach i {0 1 2 3} { set_instance_assignment -name IO_STANDARD "2.5 V" -to KEY[$i] }

# --- SLIDE SWITCHES (SW[9:0], 2.5V default on DE2-115) ---
set_location_assignment PIN_AB28 -to SW[0]
set_location_assignment PIN_AC28 -to SW[1]
set_location_assignment PIN_AC27 -to SW[2]
set_location_assignment PIN_AD27 -to SW[3]
set_location_assignment PIN_AB27 -to SW[4]
set_location_assignment PIN_AC26 -to SW[5]
set_location_assignment PIN_AD26 -to SW[6]
set_location_assignment PIN_AB26 -to SW[7]
set_location_assignment PIN_AC25 -to SW[8]
set_location_assignment PIN_AB25 -to SW[9]
foreach i {0 1 2 3 4 5 6 7 8 9} { set_instance_assignment -name IO_STANDARD "2.5 V" -to SW[$i] }

# --- RED LEDS (LEDR[9:0], 2.5V default on DE2-115) ---
set_location_assignment PIN_G19  -to LEDR[0]
set_location_assignment PIN_F19  -to LEDR[1]
set_location_assignment PIN_E19  -to LEDR[2]
set_location_assignment PIN_F21  -to LEDR[3]
set_location_assignment PIN_F18  -to LEDR[4]
set_location_assignment PIN_E18  -to LEDR[5]
set_location_assignment PIN_J19  -to LEDR[6]
set_location_assignment PIN_H19  -to LEDR[7]
set_location_assignment PIN_J17  -to LEDR[8]
set_location_assignment PIN_G17  -to LEDR[9]
foreach i {0 1 2 3 4 5 6 7 8 9} { set_instance_assignment -name IO_STANDARD "2.5 V" -to LEDR[$i] }

# --- HEX0 (active-low, 2.5V) ---
set_location_assignment PIN_G18  -to HEX0[0]
set_location_assignment PIN_F22  -to HEX0[1]
set_location_assignment PIN_E17  -to HEX0[2]
set_location_assignment PIN_L26  -to HEX0[3]
set_location_assignment PIN_L25  -to HEX0[4]
set_location_assignment PIN_J22  -to HEX0[5]
set_location_assignment PIN_H22  -to HEX0[6]

# --- HEX1 (active-low, 2.5V) ---
set_location_assignment PIN_M24  -to HEX1[0]
set_location_assignment PIN_Y22  -to HEX1[1]
set_location_assignment PIN_W21  -to HEX1[2]
set_location_assignment PIN_W22  -to HEX1[3]
set_location_assignment PIN_W25  -to HEX1[4]
set_location_assignment PIN_U23  -to HEX1[5]
set_location_assignment PIN_U24  -to HEX1[6]

# --- HEX2 (active-low, 2.5V) ---
set_location_assignment PIN_AA25 -to HEX2[0]
set_location_assignment PIN_AA26 -to HEX2[1]
set_location_assignment PIN_Y25  -to HEX2[2]
set_location_assignment PIN_W26  -to HEX2[3]
set_location_assignment PIN_Y26  -to HEX2[4]
set_location_assignment PIN_W27  -to HEX2[5]
set_location_assignment PIN_W28  -to HEX2[6]

# --- HEX3 (active-low, 2.5V) ---
set_location_assignment PIN_V21  -to HEX3[0]
set_location_assignment PIN_U21  -to HEX3[1]
set_location_assignment PIN_AB20 -to HEX3[2]
set_location_assignment PIN_AA21 -to HEX3[3]
set_location_assignment PIN_AD24 -to HEX3[4]
set_location_assignment PIN_AF23 -to HEX3[5]
set_location_assignment PIN_Y19  -to HEX3[6]

# --- HEX4 (active-low, 3.3-V LVTTL on DE2-115) ---
set_location_assignment PIN_AB19 -to HEX4[0]
set_location_assignment PIN_AA19 -to HEX4[1]
set_location_assignment PIN_AG21 -to HEX4[2]
set_location_assignment PIN_AH21 -to HEX4[3]
set_location_assignment PIN_AE19 -to HEX4[4]
set_location_assignment PIN_AF19 -to HEX4[5]
set_location_assignment PIN_AE18 -to HEX4[6]

# --- HEX5 (active-low, 3.3-V LVTTL on DE2-115) ---
set_location_assignment PIN_AD18 -to HEX5[0]
set_location_assignment PIN_AC18 -to HEX5[1]
set_location_assignment PIN_AB18 -to HEX5[2]
set_location_assignment PIN_AH19 -to HEX5[3]
set_location_assignment PIN_AG19 -to HEX5[4]
set_location_assignment PIN_AF18 -to HEX5[5]
set_location_assignment PIN_AH18 -to HEX5[6]

foreach h {HEX0 HEX1 HEX2} {
    foreach i {0 1 2 3 4 5 6} { set_instance_assignment -name IO_STANDARD "2.5 V" -to ${h}[$i] }
}
# HEX3 spans 2.5V / 3.3-V banks on DE2-115 (PIN_V21, U21 = 2.5V; AB20..Y19 = 3.3-V)
foreach i {0 1}       { set_instance_assignment -name IO_STANDARD "2.5 V"       -to HEX3[$i] }
foreach i {2 3 4 5 6} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to HEX3[$i] }
foreach h {HEX4 HEX5} {
    foreach i {0 1 2 3 4 5 6} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to ${h}[$i] }
}
