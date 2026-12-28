FROM setright-ssh
COPY --chmod=700 operator-helper /operator-helper
COPY --chmod=700 retention-report /retention-report
COPY --chmod=755 retention-request /public/retention-request
COPY helper-data/ /fixtures/
COPY --chmod=644 theme.json retention.json /public/
RUN chmod 700 /fixtures
WORKDIR /trial
CMD ["/usr/bin/sleep", "infinity"]
