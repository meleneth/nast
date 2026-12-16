FROM ruby:4.0.10-trixie AS test
WORKDIR /app
COPY . .
RUN bundle install
CMD ["bundle", "exec", "rspec"]
