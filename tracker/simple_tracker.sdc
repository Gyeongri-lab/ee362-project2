create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty
# Inputs cross into the clock domain through synchronizers.
set_false_path -from [get_ports {HUSKY_RX}] -to [get_registers {*|u_rx|rx_meta}]
set_false_path -from [get_ports {SW[*]}] -to [get_registers {*sw_meta*}]
set_false_path -from [get_ports {KEY[0]}]
# Outputs carry asynchronous UART/PWM/LED signals; no external sampling clock.
set_output_delay -clock CLOCK_50 0.000 [get_ports {HUSKY_TX PAN_PWM TILT_PWM DIAG_TX LEDR[*] LEDG[*]}]
