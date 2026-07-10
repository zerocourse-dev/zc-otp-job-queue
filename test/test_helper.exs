# Each test case boots its own supervision tree with start_supervised!/1,
# so stop the globally-started application first.
Application.stop(:job_queue)

ExUnit.start()
