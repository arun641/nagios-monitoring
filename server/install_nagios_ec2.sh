#!/usr/bin/env bash
#
# install_nagios_ec2.sh — install Nagios Core + NRDP on an Ubuntu EC2 host.
# Run as root on a fresh Ubuntu 22.04/24.04 instance.
#
set -euo pipefail
[[ $EUID -ne 0 ]] && { echo "run as root" >&2; exit 1; }

NAGIOS_VER="4.5.9"

echo "1/5 installing build deps + Apache + PHP..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get -y install \
    autoconf gcc libc6 make wget unzip apache2 php libapache2-mod-php \
    libgd-dev monitoring-plugins

echo "2/5 building Nagios Core ${NAGIOS_VER}..."
cd /tmp
wget -q "https://github.com/NagiosEnterprises/nagioscore/releases/download/nagios-${NAGIOS_VER}/nagios-${NAGIOS_VER}.tar.gz"
tar xzf "nagios-${NAGIOS_VER}.tar.gz"
cd "nagios-${NAGIOS_VER}"
./configure --with-httpd-conf=/etc/apache2/sites-enabled >/dev/null
make all >/dev/null
make install-groups-users install install-daemoninit install-commandmode \
     install-config install-webconf >/dev/null

echo "3/5 enabling Apache modules + web login (nagiosadmin)..."
a2enmod rewrite cgi >/dev/null
htpasswd -b -c /usr/local/nagios/etc/htpasswd.users nagiosadmin "ChangeMe123!"

echo "4/5 installing NRDP agent for passive checks..."
cd /tmp
wget -q "https://github.com/NagiosEnterprises/nrdp/archive/refs/heads/master.zip" -O nrdp.zip
unzip -q nrdp.zip
mkdir -p /usr/local/nrdp
cp -r nrdp-master/server/* /usr/local/nrdp/
# NOTE: set an API token in /usr/local/nrdp/config.inc.php and point the web
# server at /usr/local/nrdp (Apache alias). See NRDP docs.

echo "5/5 starting services..."
systemctl enable --now apache2 nagios

echo "Nagios installed. Web UI: http://<ec2-ip>/nagios (user: nagiosadmin)"
echo "Remember: change the nagiosadmin password and set the NRDP token."
