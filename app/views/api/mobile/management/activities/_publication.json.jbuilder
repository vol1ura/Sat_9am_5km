protocol_loaded = @capabilities&.dig(:manage_results)
blockers = Activities::PublicationReadiness.call(
  activity,
  results: (@results if protocol_loaded),
  result_issues: (@result_issues if protocol_loaded),
)

json.ready blockers.empty?
json.blockers blockers
json.results_count protocol_loaded ? @results.size : activity.results.size
json.volunteers_count (@volunteers || activity.volunteers).size
