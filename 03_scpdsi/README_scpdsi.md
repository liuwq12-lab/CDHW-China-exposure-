# sc-PDSI external program

## Program and citation

The weekly self-calibrating Palmer Drought Severity Index was computed with
the standalone **PDSI program version 2.0** (University of Nebraska-Lincoln,
2003), run city by city from the Windows command line. The methodological
citation is:

> Wells, N., Goddard, S., & Hayes, M. J. (2004). A self-calibrating Palmer
> Drought Severity Index. *Journal of Climate*, 17(12), 2335-2351.
> https://doi.org/10.1175/1520-0442(2004)017<2335:ASPDSI>2.0.CO;2

The paper is cited for the method. The program and its manual are distributed
separately by the UNL GreenLeaf Project (the NADSS address printed in the
paper is no longer active). **No file downloaded from that site is included
in this repository**; readers obtain them directly:

- Program, C++ source and example inputs:
  https://greenleaf.unl.edu/downloads/scPDSI.zip
- scPDSI User Manual: https://greenleaf.unl.edu/downloads/scPDSI_Manual.pdf
- Project page: https://greenleaf.unl.edu/

The executable used here is `sc-pdsi.exe` (194,982 bytes, MD5
`f3e9f605012422ec759153ed3195f3c4`); the checksum lets readers confirm they
have the same build. All input formats and run options are documented in the
manual linked above.

## Running the program

The index is produced by running `sc-pdsi.exe` from the command line in
each city directory. Its input files are prepared by the reader following
the official manual linked above; no R package computes sc-PDSI.
