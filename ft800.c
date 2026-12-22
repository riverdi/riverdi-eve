
// AN_312 FT800 header
#include "ft800.h"
#include "platform.h"
#include "App_Common.h"
//#include "FT800_2.h"
//#include "FT800_cmd.h"
//#include "stm32f2xx_hal.h"

// AN_312 FT800 pin definitions
#define FT800_PD_N	GPIO_PIN_10
#define FT800_CS_N	GPIO_PIN_12

// AN312 FT800 screen size - uncomment the appropriate size
//#define LCD_QVGA																			// VM800B/C 3.5" QVGA - 320x240
#define LCD_WQVGA																				// VM800B/C 4.3" & 5.0" WQVGA - 480x272

// Global Variables

// AN_312 FT800 pins
unsigned int ft800irqPin;																// Interrupt from FT800 to Arduino - not used here
unsigned int ft800pwrPin;																// PD_N from Arduino to FT800 - effectively FT800 reset
unsigned int ft800csPin;																// SPI chip select - defined separately since it's manipulated with GPIO calls

// AN_312 LCD display parameters
unsigned int lcdWidth;																	// Active width of LCD display
unsigned int lcdHeight;																	// Active height of LCD display
unsigned int lcdHcycle;																	// Total number of clocks per line
unsigned int lcdHoffset;																// Start of active line
unsigned int lcdHsync0;																	// Start of horizontal sync pulse
unsigned int lcdHsync1;																	// End of horizontal sync pulse
unsigned int lcdVcycle;																	// Total number of lines per screen
unsigned int lcdVoffset;																// Start of active screen
unsigned int lcdVsync0;																	// Start of vertical sync pulse
unsigned int lcdVsync1;																	// End of vertical sync pulse
unsigned char lcdPclk;																	// Pixel Clock
unsigned char lcdSwizzle;																// Define RGB output pins
unsigned char lcdPclkpol;																// Define active edge of PCLK

unsigned long ramDisplayList = RAM_DL;									// Set beginning of display list memory 
unsigned long ramCommandBuffer = RAM_CMD;								// Set beginning of graphics command memory

unsigned int cmdBufferRd = 0x0000;											// Used to navigate command ring buffer
unsigned int cmdBufferWr = 0x0000;											// Used to navigate command ring buffer
unsigned int cmdOffset = 0x0000;												// Used to navigate command rung buffer
unsigned char ft800Gpio;																// Used for FT800 GPIO register

// AN_312 Specific function prototypes - See full descriptions below
void ft800cmdWrite(unsigned char);
void ft800memWrite8(unsigned long, unsigned char);
void ft800memWrite16(unsigned long, unsigned int);
void ft800memWrite32(unsigned long, unsigned long);
unsigned char ft800memRead8(unsigned long);
unsigned int ft800memRead16(unsigned long);
unsigned long ft800memRead32(unsigned long);
unsigned int incCMDOffset(unsigned int, unsigned char);
void ft800DisplayOff(void);
void ft800cmdWait(void) ;
void ft800init(void);
void cmd(unsigned int command);
void cmd_incrementn(unsigned char n);
unsigned long int  ft800memWrite8s(unsigned long ftAddress, char * ftData8, int ftLength);

SPI_HandleTypeDef hspi2;
/******************************************************************************
 * Function:        void ft800init(void)
 * PreCondition:    None
 * Input:           void
 * Output:          None
 * Side Effects:    None
 * Overview:        initialize the display
 * Note:            None
 *****************************************************************************/
void ft800init(void)
{
    int duty;    
// LCD display parameters
#ifdef LCD_QVGA																					// QVGA display parameters
  lcdWidth   = 320;																			// Active width of LCD display
  lcdHeight  = 240;																			// Active height of LCD display
  lcdHcycle  = 408;																			// Total number of clocks per line
  lcdHoffset = 70;																			// Start of active line
  lcdHsync0  = 0;																				// Start of horizontal sync pulse
  lcdHsync1  = 10;																			// End of horizontal sync pulse
  lcdVcycle  = 263;																			// Total number of lines per screen
  lcdVoffset = 13;																			// Start of active screen
  lcdVsync0  = 0;																				// Start of vertical sync pulse
  lcdVsync1  = 2;																				// End of vertical sync pulse
  lcdPclk    = 8;																				// Pixel Clock
  lcdSwizzle = 2;																				// Define RGB output pins
  lcdPclkpol = 0;																				// Define active edge of PCLK
#endif

#ifdef LCD_WQVGA																				// WQVGA display parameters
  lcdWidth   = 480;																			// Active width of LCD display
  lcdHeight  = 272;																			// Active height of LCD display
  lcdHcycle  = 548;																			// Total number of clocks per line
  lcdHoffset = 43;																			// Start of active line
  lcdHsync0  = 0;																				// Start of horizontal sync pulse
  lcdHsync1  = 41;																			// End of horizontal sync pulse
  lcdVcycle  = 292;																			// Total number of lines per screen
  lcdVoffset = 12;																			// Start of active screen
  lcdVsync0  = 0;																				// Start of vertical sync pulse
  lcdVsync1  = 10;																			// End of vertical sync pulse
  lcdPclk    = 5;																				// Pixel Clock
  lcdSwizzle = 0;																				// Define RGB output pins
  lcdPclkpol = 1;																				// Define active edge of PCLK
#endif
  GPIO_InitTypeDef GPIO_InitStruct;
  GPIO_InitStruct.Pin = GPIO_PIN_5|GPIO_PIN_6|GPIO_PIN_7;
  GPIO_InitStruct.Mode = GPIO_MODE_AF_PP;
  GPIO_InitStruct.Pull = GPIO_NOPULL;
  GPIO_InitStruct.Speed = GPIO_SPEED_FREQ_HIGH;
  GPIO_InitStruct.Alternate = GPIO_AF0_SPI1;
  HAL_GPIO_Init(GPIOA, &GPIO_InitStruct);

  /* SPI MODE */
  hspi2.Instance = SPI1;
  hspi2.Init.Mode = SPI_MODE_MASTER;
  hspi2.Init.NSS = SPI_NSS_SOFT;
  hspi2.Init.BaudRatePrescaler = SPI_BAUDRATEPRESCALER_2; /* 48MHz/2 -> 24MHz */
  HAL_SPI_Init(&hspi2);

	
	HAL_GPIO_WritePin(GPIOB, FT800_PD_N, GPIO_PIN_SET); 	// Initial state of PD_N - high
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Initial state of SPI CS - high
	HAL_Delay(20);																				// Wait 20ms
	HAL_GPIO_WritePin(GPIOB, FT800_PD_N, GPIO_PIN_RESET); // Reset FT800
	HAL_Delay(20);																				// Wait 20ms
	HAL_GPIO_WritePin(GPIOB, FT800_PD_N, GPIO_PIN_SET); 	// FT800 is awake
	HAL_Delay(20);																				// Wait 20ms - required
	
  ft800cmdWrite(FT800_ACTIVE);													// Start FT800
  HAL_Delay(5);																					// Give some time to process
  ft800cmdWrite(FT800_CLKEXT);													// Set FT800 for external clock
  HAL_Delay(5);																					// Give some time to process
  ft800cmdWrite(FT800_CLK48M);													// Set FT800 for 48MHz PLL
  HAL_Delay(5);																					// Give some time to process
  						// Now FT800 can accept commands at up to 30MHz clock on SPI bus
  						//   This application leaves the SPI bus at 8MHz
///////////////////////////////
//Getting stuck in the while loop here
//////////////////////////////////
  if (ft800memRead8(REG_ID) != 0x7C)											// Read ID register - is it 0x7C?
  {
    while(1);	// If we don't get 0x7C, the ineface isn't working - halt with infinite loop
  }  
  
  ft800memWrite8(REG_PCLK, ZERO);												// Set PCLK to zero - don't clock the LCD until later
  ft800memWrite8(REG_PWM_DUTY, ZERO);										// Turn off backlight

// End of Wake-up FT800
	
//***************************************
// Initialize Display
  ft800memWrite16(REG_HSIZE,   lcdWidth);								// active display width
  ft800memWrite16(REG_HCYCLE,  lcdHcycle);							// total number of clocks per line, incl front/back porch
  ft800memWrite16(REG_HOFFSET, lcdHoffset);							// start of active line
  ft800memWrite16(REG_HSYNC0,  lcdHsync0);							// start of horizontal sync pulse
  ft800memWrite16(REG_HSYNC1,  lcdHsync1);							// end of horizontal sync pulse
  ft800memWrite16(REG_VSIZE,   lcdHeight);							// active display height
  ft800memWrite16(REG_VCYCLE,  lcdVcycle);							// total number of lines per screen, incl pre/post
  ft800memWrite16(REG_VOFFSET, lcdVoffset);							// start of active screen
  ft800memWrite16(REG_VSYNC0,  lcdVsync0);							// start of vertical sync pulse
  ft800memWrite16(REG_VSYNC1,  lcdVsync1);							// end of vertical sync pulse
  ft800memWrite8(REG_SWIZZLE,  lcdSwizzle);							// FT800 output to LCD - pin order
  ft800memWrite8(REG_PCLK_POL, lcdPclkpol);							// LCD data is clocked in on this PCLK edge
							// Don't set PCLK yet - wait for just after the first display list
// End of Initialize Display
//***************************************

	ft800DisplayOff();

//***************************************
// Write Initial Display List & Enable Display

  ramDisplayList = RAM_DL;															// start of Display List
  ft800memWrite32(ramDisplayList, DL_CLEAR_RGB); 				// Clear Color RGB   00000010 RRRRRRRR GGGGGGGG BBBBBBBB  (R/G/B = Colour values) default zero / black
  ramDisplayList += 4;																	// point to next location
  ft800memWrite32(ramDisplayList, (DL_CLEAR | CLR_COL | CLR_STN | CLR_TAG));	
																												// Clear 00100110 -------- -------- -----CST  (C/S/T define which parameters to clear)
  ramDisplayList += 4;																	// point to next location
  ft800memWrite32(ramDisplayList, DL_DISPLAY);					// DISPLAY command 00000000 00000000 00000000 00000000 (end of display list)

  ft800memWrite32(REG_DLSWAP, DLSWAP_FRAME);						// 00000000 00000000 00000000 000000SS  (SS bits define when render occurs)
																												// Nothing is being displayed yet... the pixel clock is still 0x00
  ramDisplayList = RAM_DL;															// Reset Display List pointer for next list
  
  ft800Gpio = ft800memRead8(REG_GPIO);									// Read the FT800 GPIO register for a read/modify/write operation
  ft800Gpio = ft800Gpio | 0x80;													// set bit 7 of FT800 GPIO register (DISP) - others are inputs
  ft800memWrite8(REG_GPIO, ft800Gpio);									// Enable the DISP signal to the LCD panel
  ft800memWrite8(REG_PCLK, lcdPclk);										// Now start clocking data to the LCD panel
  for(duty = 0; duty <= 128; duty++)
  {
    ft800memWrite8(REG_PWM_DUTY, duty);									// Turn on backlight - ramp up slowly to full brighness
    HAL_Delay(10);
  }

// End of Write Initial Display List & Enable Display
//***************************************	
	
}

void ft800_send_spi(uint8_t * data, uint16_t size) {
    unsigned char spi_data[64];
    memcpy(&spi_data,data,size);
    HAL_SPI_Transmit(&hspi2, (uint8_t *)&spi_data, size, 1); 			// Send Memory Write plus high address byte
}

void ft800_write_addr(unsigned long ftAddress) {
	unsigned char cTempAddr[3];														// FT800 Memory Address
	cTempAddr[0] = (char) (ftAddress >> 16) | MEM_WRITE;	// Compose the command and address to send
	cTempAddr[1] = (char) (ftAddress >> 8);								// middle byte
	cTempAddr[2] = (char) (ftAddress);										// low byte
    ft800_send_spi((uint8_t *)&cTempAddr,sizeof(cTempAddr));
}

void ft800_read_addr(unsigned long ftAddress) {
	unsigned char cTempAddr[4];														// FT800 Memory Address
	cTempAddr[0] = (char) (ftAddress >> 16) | MEM_READ;		// Compose the command and address to send
	cTempAddr[1] = (char) (ftAddress >> 8);								// middle byte
	cTempAddr[2] = (char) (ftAddress);										// low byte
	cTempAddr[3] = 0;										// low byte
    ft800_send_spi((uint8_t *)&cTempAddr,sizeof(cTempAddr));
}

void cmd_incrementn(unsigned char n){
    cmdOffset=(cmdOffset+n)%4096;
}

void cmd(unsigned int command){
    ft800memWrite32(RAM_CMD + cmdOffset, command);
		cmd_incrementn(4);
}

void ft800cmdWait(void) {
		// Wait for graphics processor to complete executing the current command list
		// This happens when REG_CMD_READ matches REG_CMD_WRITE, indicating that all commands
		// have been executed.  The next commands get executed when REG_CMD_WRITE is updated again...
		// then REG_CMD_READ again catches up to REG_CMD_WRITE
		// This is a 4Kbyte ring buffer, so keep pointers within the 4K roll-over
		do
		{
			cmdBufferRd = ft800memRead16(REG_CMD_READ);					// Read the graphics processor read pointer
			cmdBufferWr = ft800memRead16(REG_CMD_WRITE); 				// Read the graphics processor write pointer
		}while (cmdBufferWr != cmdBufferRd);									// Wait until the two registers match
		  
		cmdOffset = cmdBufferWr;															// The new starting point the first location after the last command
}

void ft800DisplayOff(void) {
//***************************************
// Configure Touch and Audio - not used in this example, so disable both
  ft800memWrite8(REG_TOUCH_MODE, ZERO);									// Disable touch
  ft800memWrite16(REG_TOUCH_RZTHRESH, ZERO);						// Eliminate any false touches
  
  ft800memWrite8(REG_VOL_PB, ZERO);											// turn recorded audio volume down
  ft800memWrite8(REG_VOL_SOUND, ZERO);									// turn synthesizer volume down
  ft800memWrite16(REG_SOUND, 0x6000);										// set synthesizer to mute
  
// End of Configure Touch and Audio
//***************************************	
}

/******************************************************************************
 * Function:        void ft800cmdWrite(ftCommand)
 * PreCondition:    None
 * Input:           ftCommand
 * Output:          None
 * Side Effects:    None
 * Overview:        Sends FT800 command
 * Note:            None
 *****************************************************************************/
void ft800cmdWrite(unsigned char ftCommand)
{
    unsigned char spi_data[3];														// FT800 Memory Address
	spi_data[0] = (char) ftCommand;		// Compose the command and address to send
	spi_data[1] = 0;								// middle byte
	spi_data[2] = 0;										// low byte

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low
	HAL_SPI_Transmit(&hspi2, (uint8_t *)&spi_data, sizeof(spi_data), 1);						// Send command
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high
}

/******************************************************************************
 * Function:        void ft800memWritexx(ftAddress, ftDataxx, ftLength)
 * PreCondition:    None
 * Input:           ftAddress = FT800 memory space address
 *                  ftDataxx = a byte, int or long to send
 * Output:          None
 * Side Effects:    None
 * Overview:        Writes FT800 internal address space
 * Note:            "xx" is one of 8, 16 or 32
 *****************************************************************************/
void ft800memWrite8(unsigned long ftAddress, unsigned char ftData8)
{
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low
    ft800_write_addr(ftAddress);
    HAL_SPI_Transmit(&hspi2, &ftData8, sizeof(ftData8), 1000);	// Send data byte	
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high
}

#include <string.h>

unsigned char ft800memWriteString(unsigned long ftAddress,char * s)
{
    uint16_t length = 0;
    int j;
    length = strlen(s);//last for the null termination 
    length +=1;
    //s[length] = '\0';
    if ((length)%4) {
        length += 4-length%4 ;
    }
    HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low
    ft800_write_addr(ftAddress);
    HAL_SPI_Transmit(&hspi2, (uint8_t *)s++, length, 1);						// Send data byte	
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high
	return length;
}

/******************************************************************************
 * Function:        void ft800memWritexx(ftAddress, ftDataxx, ftLength)
 * PreCondition:    None
 * Input:           ftAddress = FT800 memory space address
 *                  ftDataxx = a byte, int or long to send
 * Output:          None
 * Side Effects:    None
 * Overview:        Writes FT800 internal address space
 * Note:            "xx" is one of 8, 16 or 32
 *****************************************************************************/
unsigned long int ft800memWrite8s(unsigned long ftAddress, char * ftData8, int ftLength)
{
	int j=0;
    HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low
    ft800_write_addr(ftAddress);

    if (ftLength%4) {
        ftLength += 4-ftLength%4;
    }
    while (ftLength) {

        if (ftLength > 0xFFFF)  {
            HAL_SPI_Transmit(&hspi2, (uint8_t *)&ftData8[j*0xFFFF], 0xFFFF, 1);
            ftLength -=  0xFFFF;      // Send data byte	
        } else {
            HAL_SPI_Transmit(&hspi2, (uint8_t *)&ftData8[j*0xFFFF], ftLength, 1);
            ftLength =  0;      // Send data byte	
        }
        j++;
    }
    HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high
    ft800cmdWait();
    //HAL_SPI_Transmit(&hspi2, (uint8_t *)&ftData8[j*0xFFFF], ftLength, 0);						// Send data byte	
	
	return ((j*0xFFFF)+ftLength);
}

void ft800memWrite16(unsigned long ftAddress, unsigned int ftData16)
{
	unsigned char cTempData[2];														// 16-bit data to write

	cTempData[1] = (char) (ftData16 >> 8);								// Compose data to be sent - high byte
	cTempData[0] = (char) (ftData16);											// low byte
	
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low
  
    ft800_write_addr(ftAddress);
    ft800_send_spi((uint8_t *)&cTempData,sizeof(cTempData));

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high
}

void ft800memWrite32(unsigned long ftAddress, unsigned long ftData32)
{
	unsigned char cTempData[4];														// 32-bit data to write

	cTempData[3] = (char) (ftData32 >> 24);								// Compose data to be sent - high byte
	cTempData[2] = (char) (ftData32 >> 16);								// 
	cTempData[1] = (char) (ftData32 >> 8);								//
	cTempData[0] = (char) (ftData32);											// low byte
	
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low
  
    ft800_write_addr(ftAddress);
    ft800_send_spi((uint8_t *)&cTempData,sizeof(cTempData));
	
	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high
}
/******************************************************************************
 * Function:        unsigned char ft800memReadxx(ftAddress, ftLength)
 * PreCondition:    None
 * Input:           ftAddress = FT800 memory space address
 * Output:          ftDataxx (byte, int or long)
 * Side Effects:    None
 * Overview:        Reads FT800 internal address space
 * Note:            "xx" is one of 8, 16 or 32
 *****************************************************************************/
 static  uint8_t resp = ZERO;	
unsigned char ft800memRead8(unsigned long ftAddress)
{
    //unsigned char cTempData = ZERO;													// Place-holder for 8-bits being read

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low

    ft800_read_addr(ftAddress);
	
    HAL_SPI_Receive(&hspi2, (uint8_t *)&resp, sizeof(resp), 1);				// Receive data byte

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high

  return resp;																				// Return 8-bits
}

unsigned int ft800memRead16(unsigned long ftAddress)
{
    unsigned int ftData16;																// 16-bits to return

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low

    ft800_read_addr(ftAddress);

    HAL_SPI_Receive(&hspi2, (uint8_t *)&ftData16, sizeof(ftData16), 1);				// Receive data byte

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high

  return ftData16;																			// Return 16-bits
}

unsigned long ft800memRead32(unsigned long ftAddress)
{
    unsigned long ftData32;																// 32-bits to return

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_RESET);	// Set chip select low

    ft800_read_addr(ftAddress);

    HAL_SPI_Receive(&hspi2, (uint8_t *)&ftData32, sizeof(ftData32), 1);				// Receive data byte

	HAL_GPIO_WritePin(GPIOB, FT800_CS_N, GPIO_PIN_SET);		// Set chip select high

  return ftData32;																			// Return 32-bits
}

/******************************************************************************
 * Function:        void incCMDOffset(currentOffset, commandSize)
 * PreCondition:    None
 *                    starting a command list
 * Input:           currentOffset = graphics processor command list pointer
 *                  commandSize = number of bytes to increment the offset
 * Output:          newOffset = the new ring buffer pointer after adding the command
 * Side Effects:    None
 * Overview:        Adds commandSize to the currentOffset.  
 *                  Checks for 4K ring-buffer offset roll-over 
 * Note:            None
 *****************************************************************************/
unsigned int incCMDOffset(unsigned int currentOffset, unsigned char commandSize)
{
    unsigned int newOffset;															// Used to hold new offset
    newOffset = currentOffset + commandSize;						// Calculate new offset
    if(newOffset > 4095)																// If new offset past boundary...
    {
        newOffset = (newOffset - 4096);									// ... roll over pointer
    }
		cmdOffset = newOffset;
    return newOffset;																		// Return new offset
}
