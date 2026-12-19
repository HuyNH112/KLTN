# =============================================================================
# de2_ep2c35_pins.tcl
# Official Terasic DE2 (Cyclone II EP2C35F672C6) Pin Assignments
# 67 physical I/O pins: CLOCK_50, KEY[3:0], SW[9:0], LEDR[9:0], HEX0..HEX5
# =============================================================================

# --- CLOCK (50 MHz) ---
set_location_assignment PIN_N2   -to CLOCK_50
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to CLOCK_50

# --- PUSH BUTTONS (KEY[3:0], active-low) ---
set_location_assignment PIN_G26  -to KEY[0]
set_location_assignment PIN_N23  -to KEY[1]
set_location_assignment PIN_P23  -to KEY[2]
set_location_assignment PIN_W26  -to KEY[3]
foreach i {0 1 2 3} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to KEY[$i] }

# --- SLIDE SWITCHES (SW[9:0]) ---
set_location_assignment PIN_N25  -to SW[0]
set_location_assignment PIN_N26  -to SW[1]
set_location_assignment PIN_P25  -to SW[2]
set_location_assignment PIN_AE14 -to SW[3]
set_location_assignment PIN_AF14 -to SW[4]
set_location_assignment PIN_AD13 -to SW[5]
set_location_assignment PIN_AC13 -to SW[6]
set_location_assignment PIN_C13  -to SW[7]
set_location_assignment PIN_B13  -to SW[8]
set_location_assignment PIN_A13  -to SW[9]
foreach i {0 1 2 3 4 5 6 7 8 9} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to SW[$i] }

# --- RED LEDS (LEDR[9:0]) ---
set_location_assignment PIN_AE23 -to LEDR[0]
set_location_assignment PIN_AF23 -to LEDR[1]
set_location_assignment PIN_AB21 -to LEDR[2]
set_location_assignment PIN_AC22 -to LEDR[3]
set_location_assignment PIN_AD22 -to LEDR[4]
set_location_assignment PIN_AD23 -to LEDR[5]
set_location_assignment PIN_AD21 -to LEDR[6]
set_location_assignment PIN_AC21 -to LEDR[7]
set_location_assignment PIN_AA14 -to LEDR[8]
set_location_assignment PIN_Y13  -to LEDR[9]
foreach i {0 1 2 3 4 5 6 7 8 9} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to LEDR[$i] }

# --- HEX0 (active-low) ---
set_location_assignment PIN_AF10 -to HEX0[0]
set_location_assignment PIN_AB12 -to HEX0[1]
set_location_assignment PIN_AC12 -to HEX0[2]
set_location_assignment PIN_AD11 -to HEX0[3]
set_location_assignment PIN_AE11 -to HEX0[4]
set_location_assignment PIN_V14  -to HEX0[5]
set_location_assignment PIN_V13  -to HEX0[6]

# --- HEX1 (active-low) ---
set_location_assignment PIN_V20  -to HEX1[0]
set_location_assignment PIN_V21  -to HEX1[1]
set_location_assignment PIN_W21  -to HEX1[2]
set_location_assignment PIN_Y22  -to HEX1[3]
set_location_assignment PIN_AA24 -to HEX1[4]
set_location_assignment PIN_AA23 -to HEX1[5]
set_location_assignment PIN_AB24 -to HEX1[6]

# --- HEX2 (active-low) ---
set_location_assignment PIN_AB23 -to HEX2[0]
set_location_assignment PIN_V22  -to HEX2[1]
set_location_assignment PIN_AC25 -to HEX2[2]
set_location_assignment PIN_AC26 -to HEX2[3]
set_location_assignment PIN_AB26 -to HEX2[4]
set_location_assignment PIN_AB25 -to HEX2[5]
set_location_assignment PIN_Y24  -to HEX2[6]

# --- HEX3 (active-low) ---
set_location_assignment PIN_Y23  -to HEX3[0]
set_location_assignment PIN_AA25 -to HEX3[1]
set_location_assignment PIN_AA26 -to HEX3[2]
set_location_assignment PIN_Y26  -to HEX3[3]
set_location_assignment PIN_Y25  -to HEX3[4]
set_location_assignment PIN_U22  -to HEX3[5]
set_location_assignment PIN_W24  -to HEX3[6]

# --- HEX4 (active-low) ---
set_location_assignment PIN_U9   -to HEX4[0]
set_location_assignment PIN_U1   -to HEX4[1]
set_location_assignment PIN_U2   -to HEX4[2]
set_location_assignment PIN_T4   -to HEX4[3]
set_location_assignment PIN_R7   -to HEX4[4]
set_location_assignment PIN_R6   -to HEX4[5]
set_location_assignment PIN_T3   -to HEX4[6]

# --- HEX5 (active-low) ---
set_location_assignment PIN_T2   -to HEX5[0]
set_location_assignment PIN_P6   -to HEX5[1]
set_location_assignment PIN_P7   -to HEX5[2]
set_location_assignment PIN_T9   -to HEX5[3]
set_location_assignment PIN_R5   -to HEX5[4]
set_location_assignment PIN_R4   -to HEX5[5]
set_location_assignment PIN_R3   -to HEX5[6]

foreach h {HEX0 HEX1 HEX2 HEX3 HEX4 HEX5} {
    foreach i {0 1 2 3 4 5 6} {
        set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to ${h}[$i]
    }
}
