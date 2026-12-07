import { fireEvent, render, screen } from '@testing-library/react'
import { TicketParts } from '../../resources/js/components/TicketParts'
import type { TicketPartRequest } from '../../resources/js/types'

const mockRouterPost = jest.fn()
const mockFormPost = jest.fn()
const mockFormReset = jest.fn()

jest.mock('@inertiajs/react', () => {
  const React = require('react')
  return {
    router: {
      post: (...args: unknown[]) => mockRouterPost(...args),
    },
    useForm: (initial: Record<string, unknown>) => {
      const [data, setDataState] = React.useState(initial)
      return {
        data,
        setData: (key: string, value: unknown) => setDataState((prev: Record<string, unknown>) => ({ ...prev, [key]: value })),
        post: (...args: unknown[]) => mockFormPost(...args),
        reset: () => mockFormReset(),
        processing: false,
      }
    },
  }
})

const parts = [
  { id: 1, sku: 'FOP-P0001', name: 'Brake pad set', stock_quantity: 5 },
  { id: 2, sku: 'FOP-P0002', name: 'Oil filter', stock_quantity: 12 },
]

const requests: TicketPartRequest[] = [
  { id: 101, part: parts[0], quantity_requested: 2, quantity_fulfilled: 0 },
  { id: 102, part: parts[1], quantity_requested: 1, quantity_fulfilled: 1 },
]

describe('TicketParts', () => {
  beforeEach(() => {
    mockRouterPost.mockClear()
    mockFormPost.mockClear()
    mockFormReset.mockClear()
  })

  it('renders part requests with badges and submits request/fulfill actions when canManage is true', () => {
    render(<TicketParts ticketId={12} requests={requests} parts={parts} canManage={true} />)

    expect(screen.getByText('Brake pad set')).toBeInTheDocument()
    expect(screen.getByText('awaiting parts')).toBeInTheDocument()
    expect(screen.getByText('ready')).toBeInTheDocument()

    const qtyInput = screen.getByLabelText('Quantity of Brake pad set to fulfill')
    fireEvent.change(qtyInput, { target: { value: '2' } })
    const fulfillButtons = screen.getAllByRole('button', { name: 'Fulfill part request' })
    fireEvent.submit(fulfillButtons[0].closest('form')!)

    expect(mockRouterPost).toHaveBeenCalledWith(
      '/maintenance_tickets/12/ticket_parts/101/fulfill',
      { quantity: 2 },
      { preserveScroll: true }
    )

    fireEvent.change(screen.getByLabelText('Select part'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Quantity to request'), { target: { value: '3' } })
    fireEvent.submit(screen.getByRole('button', { name: 'Request part' }).closest('form')!)

    expect(mockFormPost).toHaveBeenCalledWith('/maintenance_tickets/12/ticket_parts', expect.any(Object))
  })

  it('hides part request and fulfillment forms when canManage is false', () => {
    render(<TicketParts ticketId={12} requests={requests} parts={parts} canManage={false} />)

    expect(screen.getByText('Brake pad set')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Request part' })).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Fulfill part request' })).not.toBeInTheDocument()
  })
})
