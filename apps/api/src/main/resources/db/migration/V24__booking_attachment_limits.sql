INSERT IGNORE INTO system_settings(setting_key,setting_value,value_type,description) VALUES
  ('BOOKING_MAX_PHOTOS','5','NUMBER','Booking photos per booking (0 to 5)'),
  ('BOOKING_MAX_VIDEOS','2','NUMBER','Booking videos per booking (0 to 2)'),
  ('BOOKING_PHOTO_MB','5','NUMBER','Booking photo upload limit in MB (1 to 5)'),
  ('BOOKING_VIDEO_MB','25','NUMBER','Booking video upload limit in MB (1 to 25)'),
  ('BOOKING_VIDEO_SECONDS','30','NUMBER','Booking video duration in seconds (1 to 30)');
