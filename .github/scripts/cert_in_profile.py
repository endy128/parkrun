"""Exits with an error unless a certificate is one of those a profile allows.

    cert_in_profile.py profile.plist SHA1_OF_CERTIFICATE
"""
import hashlib
import plistlib
import sys

with open(sys.argv[1], "rb") as f:
    allowed = plistlib.load(f).get("DeveloperCertificates", [])
sys.exit(sys.argv[2].lower() not in [hashlib.sha1(der).hexdigest() for der in allowed])
