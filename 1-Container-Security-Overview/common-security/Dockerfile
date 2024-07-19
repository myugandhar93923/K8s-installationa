# Use an official PHP image as a base image
FROM php:7.2-apache

# Install necessary dependencies
RUN apt-get update && \
    apt-get install -y \
    git \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Enable Apache modules
RUN a2enmod rewrite

# Set up the DVWA web application
RUN git clone https://github.com/ethicalhack3r/DVWA /var/www/html/ && \
    cd /var/www/html && \
    git checkout master

# Set permissions for the DVWA directories
RUN chown -R www-data:www-data /var/www/html && \
    chmod -R 755 /var/www/html

# Configure PHP settings for DVWA
RUN cp /var/www/html/config/config.inc.php.dist /var/www/html/config/config.inc.php && \
    sed -i 's/db_password\'\''/\'password\'\''/' /var/www/html/config/config.inc.php

# Expose port 80 to the Docker host
EXPOSE 80

# Start Apache in the foreground
CMD ["apache2-foreground"]