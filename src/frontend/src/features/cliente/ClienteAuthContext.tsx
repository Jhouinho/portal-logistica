import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react'
import { clienteApi, type ClienteConfig, type ClienteMe } from './clienteApi'

type State = {
  cliente: ClienteMe | null
  loading: boolean
  /** false = fase só consulta (default seguro se a API falhar). */
  criacaoPedidosEnabled: boolean
  setCliente: (c: ClienteMe | null) => void
  refresh: () => Promise<void>
  logout: () => Promise<void>
}

const Ctx = createContext<State | null>(null)

export function ClienteAuthProvider({ children }: { children: ReactNode }) {
  const [cliente, setCliente] = useState<ClienteMe | null>(null)
  const [loading, setLoading] = useState(true)
  const [criacaoPedidosEnabled, setCriacaoPedidosEnabled] = useState(false)

  const refresh = useCallback(async () => {
    try {
      const me = await clienteApi.me()
      setCliente(me)
      try {
        const cfg: ClienteConfig = await clienteApi.config()
        setCriacaoPedidosEnabled(Boolean(cfg.criacaoPedidosEnabled))
      } catch {
        setCriacaoPedidosEnabled(false)
      }
    } catch {
      setCliente(null)
      setCriacaoPedidosEnabled(false)
    }
  }, [])

  useEffect(() => {
    refresh().finally(() => setLoading(false))
  }, [refresh])

  const logout = useCallback(async () => {
    try {
      await clienteApi.logout()
    } finally {
      setCliente(null)
      setCriacaoPedidosEnabled(false)
    }
  }, [])

  const setClienteAndConfig = useCallback((c: ClienteMe | null) => {
    setCliente(c)
    if (!c) {
      setCriacaoPedidosEnabled(false)
      return
    }
    void clienteApi
      .config()
      .then((cfg) => setCriacaoPedidosEnabled(Boolean(cfg.criacaoPedidosEnabled)))
      .catch(() => setCriacaoPedidosEnabled(false))
  }, [])

  const value = useMemo(
    () => ({
      cliente,
      loading,
      criacaoPedidosEnabled,
      setCliente: setClienteAndConfig,
      refresh,
      logout,
    }),
    [cliente, loading, criacaoPedidosEnabled, setClienteAndConfig, refresh, logout],
  )

  return <Ctx.Provider value={value}>{children}</Ctx.Provider>
}

export function useClienteAuth() {
  const ctx = useContext(Ctx)
  if (!ctx) throw new Error('useClienteAuth fora de ClienteAuthProvider')
  return ctx
}
