module background_rom (
    input CLOCK_50,
    input [16:0] address,
    output [8:0] color
);
    altsyncram BackgroundMemory (
        .clock0(CLOCK_50),
        .address_a(address),
        .q_a(color)
    );
    defparam
        BackgroundMemory.operation_mode = "ROM",
        BackgroundMemory.width_a = 9,   // 9-bit colour RRR_GGG_BBB, same as the VGA adapter
        BackgroundMemory.widthad_a = 17,   // 2^17 = 131072 >= 76800, so 17 bits can address every pixel
        BackgroundMemory.numwords_a = 76800,   // 320 * 240 pixels, one word per pixel
        BackgroundMemory.outdata_reg_a = "UNREGISTERED",
        BackgroundMemory.intended_device_family = "Cyclone V",
        BackgroundMemory.lpm_type = "altsyncram",
        BackgroundMemory.init_file = "./MIF/territory_background_320_9.mif";
endmodule
