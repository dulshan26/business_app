import { FunctionsError, httpsCallable } from 'firebase/functions'
import { functions } from './firebase'

/** Same flat fee as the Flutter shop (cart_controller.dart). The server applies it too. */
export const DELIVERY_FEE = 400

export interface OrderLineInput {
  productId: string
  optionName: string | null
  variantName: string | null
  quantity: number
}

export interface PlaceWebOrderInput {
  customer: {
    name: string
    phone: string
    phone2: string
    address: string
  }
  lines: OrderLineInput[]
}

export interface PlaceWebOrderResult {
  orderId: string
  totalAmount: number
}

const placeWebOrderCallable = httpsCallable<PlaceWebOrderInput, PlaceWebOrderResult>(
  functions,
  'placeWebOrder',
)

/** Orders only go through the Cloud Function: prices and stock are checked on the server. */
export async function placeWebOrder(input: PlaceWebOrderInput): Promise<PlaceWebOrderResult> {
  try {
    const result = await placeWebOrderCallable(input)
    return result.data
  } catch (error) {
    if (error instanceof FunctionsError && error.code !== 'functions/internal') {
      throw new Error(error.message)
    }
    console.error(error)
    throw new Error("Couldn't place your order. Check your connection and try again.")
  }
}
