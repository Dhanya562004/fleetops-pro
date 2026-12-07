require "test_helper"

class NightlyAnalyticsSnapshotJobTest < ActiveSupport::TestCase
  test "creates a daily analytics snapshot from FleetMetricsQuery and skips duplicate runs" do
    AnalyticsSnapshot.where(snapshot_date: Date.current).delete_all

    assert_difference("AnalyticsSnapshot.count", 1) do
      NightlyAnalyticsSnapshotJob.perform_now
    end

    snapshot = AnalyticsSnapshot.find_by!(snapshot_date: Date.current)
    assert snapshot.metrics.key?("availability_percent")
    assert snapshot.metrics.key?("tickets_by_status")

    snapshot.update!(metrics: { "preserved" => true })

    assert_no_difference("AnalyticsSnapshot.count") do
      NightlyAnalyticsSnapshotJob.perform_now
    end

    assert_equal({ "preserved" => true }, snapshot.reload.metrics)
  end
end
