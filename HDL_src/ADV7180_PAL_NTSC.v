
module ADV7180_PAL_NTSC
  (
    Clk50M,
    Rst_n,

    VGA_B,
    VGA_BLANK_N,
    VGA_CLK,
    VGA_G,
    VGA_HS,
    VGA_R,
    VGA_VS,

    I2C_SCLK,
    I2C_SDAT,

    TD_CLK27,
    TD_DATA,
    TD_HS,
    TD_RESET_N,
    TD_VS,

    tmds_clk_p,
    tmds_clk_n,
    tmds_data_p, //rgb
    tmds_data_n, //rgb

    DRAM_ADDR,
    DRAM_BA,
    DRAM_CAS_N,
    DRAM_CKE,
    DRAM_CLK,
    DRAM_CS_N,
    DRAM_DQ,
    DRAM_DQM,
    DRAM_RAS_N,
    DRAM_WE_N
  );

  input Clk50M;
  input Rst_n;

  //hdmi output
  output tmds_clk_p;
  output tmds_clk_n;
  output [2:0] tmds_data_p; //rgb
  output [2:0] tmds_data_n; //rgb

  output [7:0]VGA_B;
  output [7:0]VGA_G;
  output [7:0]VGA_R;
  output VGA_CLK;
  output VGA_HS;
  output VGA_VS;
  output VGA_BLANK_N;

  output I2C_SCLK;
  inout I2C_SDAT;

  input TD_CLK27;
  input TD_HS;
  input TD_VS;
  input [7:0]TD_DATA;
  output TD_RESET_N;

  inout [15:0]DRAM_DQ;
  output [12:0]DRAM_ADDR;
  output [1:0]DRAM_BA;
  output [1:0]DRAM_DQM;
  output DRAM_RAS_N;
  output DRAM_WE_N;
  output DRAM_CAS_N;
  output DRAM_CKE;
  output DRAM_CLK;
  output DRAM_CS_N;

  wire	CPU_CLK;
  wire	CPU_RESET;
  wire	CLK_18_4;
  wire	CLK_25;

  //	For ITU-R 656 Decoder
  wire	[15:0]	YCbCr;
  wire	[9:0]	TV_X;
  wire			TV_DVAL;

  //	For VGA Controller
  wire	[9:0]	mRed;
  wire	[9:0]	mGreen;
  wire	[9:0]	mBlue;
  wire	[10:0]	VGA_X;
  wire	[10:0]	VGA_Y;
  wire			VGA_Read;	//	VGA data request
  wire			m1VGA_Read;	//	Read odd field
  wire			m2VGA_Read;	//	Read even field

  //	For YUV 4:2:2 to YUV 4:4:4
  wire	[7:0]	mY;
  wire	[7:0]	mCb;
  wire	[7:0]	mCr;

  //	For field select
  wire [15:0] mYCbCr;
  wire [15:0] mYCbCr_d;
  wire [15:0] m1YCbCr;
  wire [15:0] m2YCbCr;
  wire [15:0] m3YCbCr;

  //	For Delay Timer
  wire TD_Stable;
  wire DLY0;
  wire DLY1;
  wire DLY2;

  //	For Down Sample
  wire [3:0]	Remain;
  wire [9:0]	Quotient;

  wire mDVAL;

  wire [15:0] m4YCbCr;
  wire [15:0] m5YCbCr;
  wire [8:0] Tmp1,Tmp2;
  wire [7:0] Tmp3,Tmp4;

  wire NTSC;
  wire PAL;

  //	Turn On TV Decoder
  assign	TD_RESET_N	=	1'b1;

  assign	m1VGA_Read	=	VGA_Y[0]		?	1'b0		:	VGA_Read	;
  assign	m2VGA_Read	=	VGA_Y[0]		?	VGA_Read	:	1'b0		;
  assign	mYCbCr_d	=	!VGA_Y[0]		?	m1YCbCr		:
         m2YCbCr		;
  assign	mYCbCr		=	m5YCbCr;

  assign	Tmp1	=	m4YCbCr[7:0]+mYCbCr_d[7:0];
  assign	Tmp2	=	m4YCbCr[15:8]+mYCbCr_d[15:8];
  assign	Tmp3	=	Tmp1[8:2]+m3YCbCr[7:1];
  assign	Tmp4	=	Tmp2[8:2]+m3YCbCr[15:9];
  assign	m5YCbCr	=	{Tmp4,Tmp3};

  //	TV Decoder Stable Check
  TD_Detect TD_Detect(
              .oTD_Stable(TD_Stable),
              .oNTSC(NTSC),
              .oPAL(PAL),
              .iTD_VS(TD_VS),
              .iTD_HS(TD_HS),
              .iRST_N(Rst_n)
            );

  //	Reset Delay Timer
  Reset_Delay Reset_Delay(
                .iCLK(Clk50M),
                .iRST(TD_Stable),
                .oRST_0(DLY0),
                .oRST_1(DLY1),
                .oRST_2(DLY2)
              );

  //	ITU-R 656 to YUV 4:2:2
  ITU_656_Decoder ITU_656_Decoder(
                    //	TV Decoder Input
                    .iTD_DATA(TD_DATA),
                    //	Position Output
                    .oTV_X(TV_X),
                    //	YUV 4:2:2 Output
                    .oYCbCr(YCbCr),
                    .oDVAL(TV_DVAL),
                    //	Control Signals
                    .iSwap_CbCr(Quotient[0]),
                    .iSkip(Remain==4'h0),
                    .iRST_N(DLY1),
                    .iCLK_27(TD_CLK27)
                  );

  //	For Down Sample 720 to 640
  DIV DIV(
        .aclr(!DLY0),
        .clock(TD_CLK27),
        .denom(4'h9),
        .numer(TV_X),
        .quotient(Quotient),
        .remain(Remain)
      );

  //	SDRAM frame buffer
  Sdram_Control_4Port	Sdram_Control_4Port(
                        //	HOST Side
                        .REF_CLK(TD_CLK27),
                        .CLK_18(),
                        .RESET_N(DLY0),

                        //	FIFO Write Side 1
                        .WR1_DATA(YCbCr),
                        .WR1(TV_DVAL),
                        .WR1_FULL(),
                        .WR1_ADDR(0),
                        .WR1_MAX_ADDR(NTSC ? 640*507 : 640*576),		//	525-18
                        .WR1_LENGTH(9'h80),
                        .WR1_LOAD(!DLY0),
                        .WR1_CLK(TD_CLK27),

                        //	FIFO Read Side 1
                        .RD1_DATA(m1YCbCr),
                        .RD1(m1VGA_Read),
                        .RD1_ADDR(NTSC ? 640*13 : 640*42),			//	Read odd field and bypess blanking
                        .RD1_MAX_ADDR(NTSC ? 640*253 : 640*282),
                        .RD1_LENGTH(9'h80),
                        .RD1_LOAD(!DLY0),
                        .RD1_CLK(clk_vga),

                        //	FIFO Read Side 2
                        .RD2_DATA(m2YCbCr),
                        .RD2(m2VGA_Read),
                        .RD2_ADDR(NTSC ? 640*267 : 640*330),			//	Read even field and bypess blanking
                        .RD2_MAX_ADDR(NTSC ? 640*507 : 640*570),
                        .RD2_LENGTH(9'h80),
                        .RD2_LOAD(!DLY0),
                        .RD2_CLK(clk_vga),

                        //	SDRAM Side
                        .SA(DRAM_ADDR),
                        .BA(DRAM_BA),
                        .CS_N(DRAM_CS_N),
                        .CKE(DRAM_CKE),
                        .RAS_N(DRAM_RAS_N),
                        .CAS_N(DRAM_CAS_N),
                        .WE_N(DRAM_WE_N),
                        .DQ(DRAM_DQ),
                        .DQM({DRAM_DQM[1],DRAM_DQM[0]}),
                        .SDR_CLK(DRAM_CLK)
                      );

  //	YUV 4:2:2 to YUV 4:4:4
  YUV422_to_444 YUV422_to_444(
                  //	YUV 4:2:2 Input
                  .iYCbCr(mYCbCr),
                  //	YUV	4:4:4 Output
                  .oY(mY),
                  .oCb(mCb),
                  .oCr(mCr),
                  //	Control Signals
                  .iX(VGA_X-160),
                  .iCLK(clk_vga),
                  .iRST_N(DLY0)
                );

  //	YCbCr 8-bit to RGB-10 bit
  YCbCr2RGB 			YCbCr2RGB(
                 //	Output Side
                 .Red(mRed),
                 .Green(mGreen),
                 .Blue(mBlue),
                 .oDVAL(mDVAL),
                 //	Input Side
                 .iY(mY),
                 .iCb(mCb),
                 .iCr(mCr),
                 .iDVAL(VGA_Read),
                 //	Control Signal
                 .iRESET(!DLY2),
                 .iCLK(clk_vga)
               );

  //	VGA Controller
  wire [9:0] vga_r10;
  wire [9:0] vga_g10;
  wire [9:0] vga_b10;
  assign VGA_R = vga_r10[9:2];
  assign VGA_G = vga_g10[9:2];
  assign VGA_B = vga_b10[9:2];

  VGA_Ctrl			VGA_Ctrl(
               //	Host Side
               .iRed(mRed),
               .iGreen(mGreen),
               .iBlue(mBlue),
               .oCurrent_X(VGA_X),
               .oCurrent_Y(VGA_Y),
               .oRequest(VGA_Read),
               //	VGA Side
               .oVGA_R(vga_r10 ),
               .oVGA_G(vga_g10 ),
               .oVGA_B(vga_b10 ),
               .oVGA_HS(VGA_HS),
               .oVGA_VS(VGA_VS),
               .oVGA_SYNC(),
               .oVGA_BLANK(VGA_BLANK_N),
               .oVGA_CLOCK(VGA_CLK),
               //	Control Signal
               .iCLK(clk_vga),
               .iRST_N(DLY2)
             );

  //	Line buffer, delay one line
  Line_Buffer Line_Buffer0	(
                .aclr(!DLY0),
                .clken(VGA_Read),
                .clock(clk_vga),
                .shiftin(mYCbCr_d),
                .shiftout(m3YCbCr)
              );

  Line_Buffer Line_Buffer1(
                .aclr(!DLY0),
                .clken(VGA_Read),
                .clock(clk_vga),
                .shiftin(m3YCbCr),
                .shiftout(m4YCbCr)
              );



  //video decoder setting
  I2C_AV_Config 	I2C_AV_Config	(
                   //	Host Side
                   .iCLK(Clk50M),
                   .iRST_N(Rst_n),
                   //	I2C Side
                   .I2C_SCLK(I2C_SCLK),
                   .I2C_SDAT(I2C_SDAT)
                 );

  dvi_encoder u_dvi_encoder(
                .pixelclk(clk_vga),// system clock
                .pixelclk5x(clk_vgax5),// system clock x5
                .rst_n(Rst_n),// reset
                .blue_din(VGA_B),// Blue data in
                .green_din(VGA_G),// Green data in
                .red_din(VGA_R),// Red data in
                .hsync(VGA_HS),// hsync data
                .vsync(VGA_VS),// vsync data
                .de(VGA_BLANK_N),// data enable
                .tmds_clk_p(tmds_clk_p),
                .tmds_clk_n(tmds_clk_n),
                .tmds_data_p(tmds_data_p),//rgb
                .tmds_data_n(tmds_data_n) //rgb
              );

  wire clk_vga;//74.25m
  wire clk_vgax5;//371.25m

  pll_hdmi pll_hdmi_inst(
             .inclk0(Clk50M),
             .c0(clk_vga),
             .c1(clk_vgax5)
           );

endmodule

