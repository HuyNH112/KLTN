# =============================================================================
# de10_standard_pins.tcl
# Official Terasic DE10-Standard (Cyclone V 5CSXFC6D6F31C6) Pin Assignments
# 67 physical I/O pins: CLOCK_50, KEY[3:0], SW[9:0], LEDR[9:0], HEX0..HEX5
# =============================================================================

# --- CLOCK ---
set_location_assignment PIN_AF14 -to CLOCK_50
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to CLOCK_50

# --- PUSH BUTTONS (KEY[3:0], active-low) ---
set_location_assignment PIN_AJ4  -to KEY[0]
set_location_assignment PIN_AK4  -to KEY[1]
set_location_assignment PIN_AA14 -to KEY[2]
set_location_assignment PIN_AA15 -to KEY[3]
foreach i {0 1 2 3} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to KEY[$i] }

# --- SLIDE SWITCHES (SW[9:0], Bank 5B/8A: 2.5V default via JP3 pins 5-6) ---
set_location_assignment PIN_AB30 -to SW[0]
set_location_assignment PIN_Y27  -to SW[1]
set_location_assignment PIN_AB28 -to SW[2]
set_location_assignment PIN_AC30 -to SW[3]
set_location_assignment PIN_W25  -to SW[4]
set_location_assignment PIN_V25  -to SW[5]
set_location_assignment PIN_AC28 -to SW[6]
set_location_assignment PIN_AD30 -to SW[7]
set_location_assignment PIN_AC29 -to SW[8]
set_location_assignment PIN_AA30 -to SW[9]
foreach i {0 1 2 3 4 5 6 7 8 9} { set_instance_assignment -name IO_STANDARD "2.5 V" -to SW[$i] }

# --- RED LEDS (LEDR[9:0]) ---
set_location_assignment PIN_AA24 -to LEDR[0]
set_location_assignment PIN_AB23 -to LEDR[1]
set_location_assignment PIN_AC23 -to LEDR[2]
set_location_assignment PIN_AD24 -to LEDR[3]
set_location_assignment PIN_AG25 -to LEDR[4]
set_location_assignment PIN_AF25 -to LEDR[5]
set_location_assignment PIN_AE24 -to LEDR[6]
set_location_assignment PIN_AF24 -to LEDR[7]
set_location_assignment PIN_AB22 -to LEDR[8]
set_location_assignment PIN_AC22 -to LEDR[9]
foreach i {0 1 2 3 4 5 6 7 8 9} { set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to LEDR[$i] }

# --- HEX0 (active-low) ---
set_location_assignment PIN_W17  -to HEX0[0]
set_location_assignment PIN_V18  -to HEX0[1]
set_location_assignment PIN_AG17 -to HEX0[2]
set_location_assignment PIN_AG16 -to HEX0[3]
set_location_assignment PIN_AH17 -to HEX0[4]
set_location_assignment PIN_AG18 -to HEX0[5]
set_location_assignment PIN_AH18 -to HEX0[6]

# --- HEX1 (active-low) ---
set_location_assignment PIN_AF16 -to HEX1[0]
set_location_assignment PIN_V16  -to HEX1[1]
set_location_assignment PIN_AE16 -to HEX1[2]
set_location_assignment PIN_AD17 -to HEX1[3]
set_location_assignment PIN_AE18 -to HEX1[4]
set_location_assignment PIN_AE17 -to HEX1[5]
set_location_assignment PIN_V17  -to HEX1[6]

# --- HEX2 (active-low) ---
set_location_assignment PIN_AA21 -to HEX2[0]
set_location_assignment PIN_AB17 -to HEX2[1]
set_location_assignment PIN_AA18 -to HEX2[2]
set_location_assignment PIN_Y17  -to HEX2[3]
set_location_assignment PIN_Y18  -to HEX2[4]
set_location_assignment PIN_AF18 -to HEX2[5]
set_location_assignment PIN_W16  -to HEX2[6]

# --- HEX3 (active-low) ---
set_location_assignment PIN_Y19  -to HEX3[0]
set_location_assignment PIN_W19  -to HEX3[1]
set_location_assignment PIN_AD19 -to HEX3[2]
set_location_assignment PIN_AA20 -to HEX3[3]
set_location_assignment PIN_AC20 -to HEX3[4]
set_location_assignment PIN_AA19 -to HEX3[5]
set_location_assignment PIN_AD20 -to HEX3[6]

# --- HEX4 (active-low) ---
set_location_assignment PIN_AD21 -to HEX4[0]
set_location_assignment PIN_AG22 -to HEX4[1]
set_location_assignment PIN_AE22 -to HEX4[2]
set_location_assignment PIN_AE23 -to HEX4[3]
set_location_assignment PIN_AG23 -to HEX4[4]
set_location_assignment PIN_AF23 -to HEX4[5]
set_location_assignment PIN_AH22 -to HEX4[6]

# --- HEX5 (active-low) ---
set_location_assignment PIN_AF21 -to HEX5[0]
set_location_assignment PIN_AG21 -to HEX5[1]
set_location_assignment PIN_AF20 -to HEX5[2]
set_location_assignment PIN_AG20 -to HEX5[3]
set_location_assignment PIN_AE19 -to HEX5[4]
set_location_assignment PIN_AF19 -to HEX5[5]
set_location_assignment PIN_AB21 -to HEX5[6]

foreach h {HEX0 HEX1 HEX2 HEX3 HEX4 HEX5} {
    foreach i {0 1 2 3 4 5 6} {
        set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to ${h}[$i]
    }
}
