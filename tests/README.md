# Tests

Two separate kinds of evidence. Do not mix them up.

## A. Sandbox tests of the files in this repository
Run on 2026-12-24 on Ubuntu 24.04.5 LTS, BIND 9.18.39-0ubuntu0.24.04.9-Ubuntu, Apache/2.4.58, with lab
addresses on loopback. All 23 checks passed. Reproduce with `sudo ./tests/run-sandbox-tests.sh`
on a disposable machine. See [sandbox-results.txt](sandbox-results.txt).

Not covered: the CentOS setup scripts end to end, SELinux, firewalld, chrony, SSSD, Kerberos
and the PowerShell scripts.

## B. Lab observations (December 2025, earlier configuration)
Recorded in the screenshots and listed in the main README under Testing and Results.
