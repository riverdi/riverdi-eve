/*
 * Copyright (c) Riverdi Sp. z o.o. sp. k. <riverdi@riverdi.com>
 *
 * Test of the SPI flash attached to a BT81x (EVE 3 and EVE 4).
 * Built in with 'make FLASH_TEST=RANDOM|FULL|FULL_AND_BOOT', see App_Flash_Test.c.
 */

#ifndef _APP_FLASH_TEST_H_
#define _APP_FLASH_TEST_H_

#include "platform.h"

/*
 * Runs the image test and the full flash test. Returns when both passed;
 * on any failure it shows a FAILURE screen and stops until reset.
 */
void App_Flash_Test(Gpu_Hal_Context_t *phost);

#endif /* _APP_FLASH_TEST_H_ */
