FROM wordpress:6-apache

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD curl -fsS http://localhost/wp-login.php > /dev/null || exit 1
