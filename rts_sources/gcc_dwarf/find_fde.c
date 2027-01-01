/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * _Unwind_Find_FDE for the unwinder of GCC: the entry of .eh_frame (FDE) that
 * describes the code at an address. libgcc has one too, but it needs a call of
 * __register_frame_info at start, and malloc. This one takes the place of it.
 * It keeps no state, so several tasks may raise at the same time.
 *
 * It reads the entries one after the other, because GNU ld has no sorted table
 * of them (--eh-frame-hdr) for every processor.
 */
#include <stddef.h>
#include <stdint.h>

struct dwarf_eh_bases
{
  void *tbase;
  void *dbase;
  void *func;
};

/* ld/eh-frame-symbols.ld */
extern const uint8_t __eh_frame_start[], __eh_frame_end[];

/* How pointers are written (DW_EH_PE_*) */
#define ENC_ABSOLUTE 0x00
#define ENC_FORMAT   0x0f
#define ENC_BASE     0x70
#define ENC_PCREL    0x10

static uint32_t
read_4 (const uint8_t *p)
{
  return p[0] | (uint32_t) p[1] << 8 | (uint32_t) p[2] << 16
    | (uint32_t) p[3] << 24;
}

static const uint8_t *
skip_leb128 (const uint8_t *p)
{
  while (*p++ & 0x80)
    ;
  return p;
}

/* How the FDEs of this CIE write the address of their code */
static uint8_t
encoding_of (const uint8_t *cie)
{
  const uint8_t *letters = cie + 9;	/* after length, id and version */
  const uint8_t *p = letters;

  if (*letters != 'z')
    return ENC_ABSOLUTE;
  while (*p++ != 0)
    ;
  if (cie[8] >= 4)
    p += 2;				/* sizes of address and segment */
  p = skip_leb128 (skip_leb128 (p));	/* alignment of code and data */
  p = cie[8] == 1 ? p + 1 : skip_leb128 (p);	/* return address */
  p = skip_leb128 (p);			/* length of what follows */
  while (*++letters != 0)
    switch (*letters)
      {
      case 'R':
	return *p;
      case 'L':
	p++;
	break;
      case 'P':				/* the personality routine */
	switch (*p & 0x07)
	  {
	  case 2:
	    p += 3;
	    break;
	  case 3:
	    p += 5;
	    break;
	  case 4:
	    p += 9;
	    break;
	  default:
	    p += 1 + sizeof (void *);
	  }
	break;
      default:				/* 'S' and 'B' have no data */
	break;
      }
  return ENC_ABSOLUTE;
}

/* The pointer at p, and what follows it */
static const uint8_t *
read_pointer (const uint8_t *p, uint8_t encoding, uintptr_t *value)
{
  size_t size = sizeof (void *);
  uintptr_t result = 0;

  switch (encoding & 0x07)
    {
    case 2:
      size = 2;
      break;
    case 3:
      size = 4;
      break;
    case 4:
      size = 8;
      break;
    }
  for (size_t i = 0; i < size && i < sizeof (result); i++)
    result |= (uintptr_t) p[i] << (8 * i);
  if ((encoding & 0x08) != 0 && size < sizeof (result)
      && (p[size - 1] & 0x80) != 0)
    result |= ~(uintptr_t) 0 << (8 * size);
  if ((encoding & ENC_BASE) == ENC_PCREL)
    result += (uintptr_t) p;
  *value = result;
  return p + size;
}

const void *
_Unwind_Find_FDE (void *pc, struct dwarf_eh_bases *bases)
{
  const uint8_t *entry = __eh_frame_start;
  const uint8_t *known = NULL;		/* the CIE of the last entry */
  uint8_t encoding = ENC_ABSOLUTE;

  while (__eh_frame_end - entry >= 8)
    {
      uint32_t length = read_4 (entry);
      uint32_t id = read_4 (entry + 4);

      if (length == 0)
	break;
      if (id != 0)			/* not a CIE, but an FDE */
	{
	  const uint8_t *cie = entry + 4 - id;
	  uintptr_t begin, size;

	  if (cie != known)
	    {
	      encoding = encoding_of (cie);
	      known = cie;
	    }
	  read_pointer (read_pointer (entry + 8, encoding, &begin),
			encoding & ENC_FORMAT, &size);
	  if ((uintptr_t) pc - begin < size)
	    {
	      bases->tbase = NULL;
	      bases->dbase = NULL;
	      bases->func = (void *) begin;
	      return entry;
	    }
	}
      entry += 4 + length;
    }
  return NULL;
}
