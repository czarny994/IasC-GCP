resource "google_pubsub_topic" "pubsub" {
  project = var.project_id
  name    = var.pubsub_name

  labels = {
    foo = "bar"
  }

  message_retention_duration = "86600s"
}