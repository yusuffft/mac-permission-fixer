# Security

Mac Permission Fixer needs Full Disk Access, so security reports matter.

Please report a problem privately: open the **Security** tab of this repository and choose **Report a vulnerability**. Do not open a public issue for it.

What the app is designed to do:

- open the macOS permission databases read-only
- run only `/usr/bin/tccutil reset`, for one app and one permission, after you confirm
- refuse an empty or unusual app ID, because a reset without one would affect every app
- never use the network
