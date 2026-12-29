# Each image created in a test generates ~7 resized versions, each by shelling
# out to ImageMagick (~15ms apiece, ~100ms per image). Almost no test looks at
# the resized pixels, so processing is off by default. The uploader tests that
# do check resized dimensions turn it on in their own setup.
[ImageUploader, FeaturedImageUploader].each { |uploader| uploader.enable_processing = false }
