FROM setright-ssh
COPY --chmod=700 operator-helper /operator-helper
COPY helper-data/ /fixtures/
COPY --chmod=644 theme.json retention.json /public/
RUN chmod 700 /fixtures
WORKDIR /trial
CMD ["/usr/bin/sleep", "infinity"]
