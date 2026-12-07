require "test_helper"

class MaintenanceTicketsControllerTest < ActionDispatch::IntegrationTest
  test "signed-out user is redirected to login on ticket endpoints" do
    ticket = create_ticket

    get maintenance_tickets_path
    assert_redirected_to new_session_path

    get maintenance_ticket_path(ticket)
    assert_redirected_to new_session_path

    patch maintenance_ticket_path(ticket), params: { maintenance_ticket: { technician_id: nil } }
    assert_redirected_to new_session_path

    post transition_maintenance_ticket_path(ticket), params: { to: "repair" }
    assert_redirected_to new_session_path
  end

  test "ops manager can list, view, assign, transition, and view activity for a ticket" do
    manager = create_user(role: "ops_manager")
    technician = create_user(role: "technician")
    vehicle = create_vehicle(status: "inspection_pending")
    ticket = create_ticket(vehicle:, status: "inspection")

    post session_path, params: { email: manager.email, password: "test-password" }

    get maintenance_tickets_path(status: "inspection")
    assert_response :success
    assert_includes response.body, "Tickets/Index"

    get maintenance_ticket_path(ticket)
    assert_response :success
    assert_includes response.body, "Tickets/Show"

    get activity_maintenance_ticket_path(ticket)
    assert_response :success

    patch maintenance_ticket_path(ticket), params: { maintenance_ticket: { technician_id: technician.id } }
    assert_redirected_to maintenance_ticket_path(ticket)
    assert_equal technician, ticket.reload.technician

    post transition_maintenance_ticket_path(ticket), params: { to: "repair", note: "Started work" }
    assert_redirected_to maintenance_ticket_path(ticket)
    assert_equal "repair", ticket.reload.status
    assert_equal "in_repair", vehicle.reload.status
  end

  test "assigned technician can transition own ticket while unassigned technician is forbidden" do
    assigned_tech = create_user(role: "technician")
    other_tech = create_user(role: "technician")
    vehicle = create_vehicle(status: "inspection_pending")
    ticket = create_ticket(vehicle:, technician: assigned_tech, status: "inspection")

    post session_path, params: { email: other_tech.email, password: "test-password" }

    patch maintenance_ticket_path(ticket), params: { maintenance_ticket: { technician_id: other_tech.id } }
    assert_response :forbidden
    assert_equal assigned_tech, ticket.reload.technician

    post transition_maintenance_ticket_path(ticket), params: { to: "repair" }
    assert_response :forbidden
    assert_equal "inspection", ticket.reload.status

    delete session_path
    post session_path, params: { email: assigned_tech.email, password: "test-password" }

    post transition_maintenance_ticket_path(ticket), params: { to: "repair", note: "Tech starting repair" }
    assert_redirected_to maintenance_ticket_path(ticket)
    assert_equal "repair", ticket.reload.status
  end

  test "illegal state transition redirects with alert and unassigning technician succeeds" do
    admin = create_user(role: "admin")
    technician = create_user(role: "technician")
    ticket = create_ticket(technician:, status: "inspection")
    post session_path, params: { email: admin.email, password: "test-password" }

    post transition_maintenance_ticket_path(ticket), params: { to: "ready" }
    assert_redirected_to maintenance_ticket_path(ticket)
    assert_match(/Cannot move ticket from inspection to ready/, flash[:alert])
    assert_equal "inspection", ticket.reload.status

    patch maintenance_ticket_path(ticket), params: { maintenance_ticket: { technician_id: "" } }
    assert_redirected_to maintenance_ticket_path(ticket)
    assert_equal "Ticket assignment updated", flash[:notice]
    assert_nil ticket.reload.technician_id
  end
end
