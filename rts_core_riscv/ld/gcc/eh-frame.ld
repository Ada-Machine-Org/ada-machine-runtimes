/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * For GNU ld: without KEEP it leaves the section out. It removes the entries
 * of code that is not in the program.
 */
    KEEP (*(.eh_frame .eh_frame.*))
