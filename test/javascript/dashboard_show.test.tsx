import { render, screen } from '@testing-library/react'
import Dashboard from '../../resources/js/pages/Dashboard/Show'
import type { Ticket } from '../../resources/js/types'

let mockFlash: Record<string, string> = {}

jest.mock('@inertiajs/react', () => ({
  Link: ({ href, children, className }: { href: string; children: React.ReactNode; className?: string }) => (
    <a href={href} className={className}>
      {children}
    </a>
  ),
  router: { delete: jest.fn() },
  usePage: () => ({
    url: '/',
    props: {
      currentUser: { id: 1, name: 'Kavya Rao', email: 'ops@fleetops.local', role: 'ops_manager' },
      flash: mockFlash,
    },
  }),
}))

const sampleTickets: Ticket[] = [
  {
    id: 101,
    title: 'Brake vibration diagnosis',
    status: 'awaiting_parts',
    priority: 'urgent',
    category: 'brakes',
    updated_at: '2026-10-16T10:00:00Z',
    estimated_hours: 4,
    vehicle: { id: 1, vin: 'FOPIN000000000001', make: 'Tata', model: 'Nexon', year: 2024, status: 'awaiting_parts', mileage: 15000 },
    technician: { id: 3, name: 'Rohan Menon', email: 'tech@fleetops.local', role: 'technician' },
  },
]

describe('Dashboard', () => {
  beforeEach(() => {
    mockFlash = {}
  })

  it('renders KPI cards, urgent tickets, and lot pressure with realistic metrics', () => {
    render(
      <Dashboard
        metrics={{
          availability_percent: 84.2,
          average_repair_hours: 4.6,
          average_downtime_hours: 11.5,
          parts_shortage_waiting_hours: 38,
          tickets_by_status: { inspection: 4, repair: 9, awaiting_parts: 5, ready: 30, cancelled: 2 },
        }}
        urgent_tickets={sampleTickets}
        full_lots={[{ id: 1, name: 'Pune Yard', city: 'Pune', capacity: 50, occupancy: 48, occupancy_percent: 96 }]}
      />
    )

    expect(screen.getByText('84.2%')).toBeInTheDocument()
    expect(screen.getByText('18')).toBeInTheDocument()
    expect(screen.getByText('4.6h')).toBeInTheDocument()
    expect(screen.getByText('Brake vibration diagnosis')).toBeInTheDocument()
    expect(screen.getByText('Pune Yard')).toBeInTheDocument()
    expect(screen.getByText('96%')).toBeInTheDocument()
  })

  it('renders zeroed KPI cards and empty panel messages when there are no active items', () => {
    render(
      <Dashboard
        metrics={{
          availability_percent: 0,
          average_repair_hours: 0,
          average_downtime_hours: 0,
          parts_shortage_waiting_hours: 0,
          tickets_by_status: {},
        }}
        urgent_tickets={[]}
        full_lots={[]}
      />
    )

    expect(screen.getByText('0.0%')).toBeInTheDocument()
    expect(screen.getByText('0.0h')).toBeInTheDocument()
    expect(screen.getByText('No urgent tickets in the queue.')).toBeInTheDocument()
    expect(screen.getByText('No lots above 85% capacity.')).toBeInTheDocument()
  })

  it('displays server flash error banner when Inertia delivers an alert', () => {
    mockFlash = { alert: 'Unable to load latest fleet metrics' }

    render(
      <Dashboard
        metrics={{
          availability_percent: 0,
          average_repair_hours: 0,
          average_downtime_hours: 0,
          parts_shortage_waiting_hours: 0,
          tickets_by_status: {},
        }}
        urgent_tickets={[]}
        full_lots={[]}
      />
    )

    expect(screen.getByRole('status')).toHaveTextContent('Unable to load latest fleet metrics')
  })
})
