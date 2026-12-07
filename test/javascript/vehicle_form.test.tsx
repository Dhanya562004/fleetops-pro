import { fireEvent, render, screen } from '@testing-library/react'
import VehicleForm from '../../resources/js/pages/Vehicles/Form'
import type { Lot } from '../../resources/js/types'

const mockPost = jest.fn()
const mockPatch = jest.fn()
let mockErrors: Record<string, string> = {}

jest.mock('@inertiajs/react', () => {
  const React = require('react')
  return {
    Head: () => null,
    Link: ({ href, children, className }: { href: string; children: React.ReactNode; className?: string }) => (
      <a href={href} className={className}>
        {children}
      </a>
    ),
    router: { delete: jest.fn() },
    usePage: () => ({
      url: '/vehicles/new',
      props: {
        currentUser: { id: 1, name: 'Kavya Rao', email: 'ops@fleetops.local', role: 'ops_manager' },
        flash: {},
      },
    }),
    useForm: (initial: Record<string, unknown>) => {
      const [data, setDataState] = React.useState(initial)
      return {
        data,
        setData: (key: string, value: unknown) => setDataState((prev: Record<string, unknown>) => ({ ...prev, [key]: value })),
        post: (...args: unknown[]) => mockPost(...args),
        patch: (...args: unknown[]) => mockPatch(...args),
        processing: false,
        errors: mockErrors,
      }
    },
  }
})

const lots: Lot[] = [{ id: 1, name: 'Bengaluru Central', city: 'Bengaluru', capacity: 54 }]

describe('VehicleForm', () => {
  beforeEach(() => {
    mockPost.mockClear()
    mockPatch.mockClear()
    mockErrors = {}
  })

  it('submits a new vehicle and renders server form_error when rejected', () => {
    const { rerender } = render(<VehicleForm vehicle={{}} lots={lots} />)

    fireEvent.change(screen.getByLabelText('VIN'), { target: { value: 'FOPIN000000000999' } })
    fireEvent.change(screen.getByLabelText('Make'), { target: { value: 'Tata' } })
    fireEvent.change(screen.getByLabelText('Model'), { target: { value: 'Nexon' } })
    fireEvent.change(screen.getByLabelText('Current lot'), { target: { value: '1' } })

    fireEvent.submit(screen.getByRole('button', { name: 'Save vehicle' }).closest('form')!)
    expect(mockPost).toHaveBeenCalledWith('/vehicles')

    rerender(<VehicleForm vehicle={{}} lots={lots} form_error="Bengaluru Central is at capacity" />)
    expect(screen.getByRole('alert')).toHaveTextContent('Bengaluru Central is at capacity')
  })

  it('displays field validation errors and uses PATCH when editing an existing vehicle', () => {
    mockErrors = { vin: 'is the wrong length (should be 17 characters)' }

    render(
      <VehicleForm
        vehicle={{ id: 42, vin: 'BAD', make: 'Tata', model: 'Punch', year: 2024, mileage: 1000, status: 'ready', lot_id: 1 }}
        lots={lots}
      />
    )

    expect(screen.getByRole('alert')).toHaveTextContent('is the wrong length (should be 17 characters)')

    fireEvent.submit(screen.getByRole('button', { name: 'Save vehicle' }).closest('form')!)
    expect(mockPatch).toHaveBeenCalledWith('/vehicles/42')
  })
})
