import type { ReactNode } from 'react'
import { BrowserRouter, Navigate, Route, Routes, useLocation, createSearchParams } from 'react-router-dom'
import { stashOperadorReturnUrl } from './features/autenticacao/safeReturnUrl'
import { CssBaseline, GlobalStyles, ThemeProvider } from '@mui/material'
import { LocalizationProvider } from '@mui/x-date-pickers/LocalizationProvider'
import { AdapterDayjs } from '@mui/x-date-pickers/AdapterDayjs'
import 'dayjs/locale/pt'
import { ColorModeProvider, useColorMode } from './shared/ColorModeContext'
import { createAppTheme } from './shared/theme'
import { AuthProvider } from './features/autenticacao/AuthContext'
import { LoginPage } from './features/autenticacao/LoginPage'
import { DefinirPasswordPage } from './features/autenticacao/DefinirPasswordPage'
import { RequireAuth } from './app/RequireAuth'
import { RequireAdmin } from './app/RequireAdmin'
import { OperacoesHubLayout } from './app/OperacoesHubLayout'
import { AppShell } from './app/AppShell'
import { ClienteAuthProvider, useClienteAuth } from './features/cliente/ClienteAuthContext'
import { RequireClienteAuth } from './features/cliente/RequireClienteAuth'
import { ClienteShell } from './features/cliente/ClienteShell'
import { ClienteLoginPage } from './features/cliente/ClienteLoginPage'
import { ClientePrimeiroAcessoPage } from './features/cliente/ClientePrimeiroAcessoPage'
import { ClienteRecuperarPage } from './features/cliente/ClienteRecuperarPage'
import { ClienteHomePage } from './features/cliente/ClienteHomePage'
import { ClienteArtigoPage } from './features/cliente/ClienteArtigoPage'
import { ClienteCarrinhoPage } from './features/cliente/ClienteCarrinhoPage'
import { ClientePedidoPage } from './features/cliente/ClientePedidoPage'
import { EncomendasHubPage } from './features/encomendas/EncomendasHubPage'
import { EncomendaDetailPage } from './features/encomendas/EncomendaDetailPage'
import { PickingPage } from './features/picking/PickingPage'
import { ExpedicaoPage } from './features/expedicao/ExpedicaoPage'
import { ConcluidasPage } from './features/concluidas/ConcluidasPage'
import { CortesQuantidadePage } from './features/cortes/CortesQuantidadePage'
import { PendentesPicagemHubPage } from './features/pendentes-picagem/PendentesPicagemHubPage'
import {
  AdministracaoLayout,
  AdminPrevisoesPage,
  AdminUtilizadoresPage,
} from './features/administracao/AdministracaoPage'
import { CentroOperacionalPage } from './features/centro/CentroOperacionalPage'
import { CentroTvPage } from './features/centro/CentroTvPage'
import { CheckInPage } from './features/checkin/CheckInPage'
import { EmEntregaPage } from './features/entrega/EmEntregaPage'
import { ExpedidoPage } from './features/expedido/ExpedidoPage'
import { PedidosMobileListPage } from './features/pedidos-mobile/PedidosMobileListPage'
import { PedidosMobileDetailPage } from './features/pedidos-mobile/PedidosMobileDetailPage'
import { OperadorShell } from './features/operador/OperadorShell'
import { getPortalScrollbarGlobalCss } from './features/centro/portalChrome'

const OPERADOR_PM_BASE = '/operador/pedidos-mobile'

/**
 * Catch-all do portal: paths `/operador…` sem match de rota filha não devem ir para `/`
 * (isso apagava o returnUrl). Encaminham para login de operador com destino preservado.
 */
function PortalUnknownRedirect() {
  const location = useLocation()
  const returnUrl = `${location.pathname}${location.search}`
  const isOperador = returnUrl === '/operador' || returnUrl.startsWith('/operador/')
  if (isOperador) {
    stashOperadorReturnUrl(returnUrl)
    return (
      <Navigate
        to={{
          pathname: '/login',
          search: `?${createSearchParams({ returnUrl })}`,
        }}
        state={{ returnUrl }}
        replace
      />
    )
  }
  return <Navigate to="/" replace />
}

/** Rotas do portal (cookie). A Vista TV fica fora — sem AuthProvider / sem login. */
function PortalRoutes() {
  return (
    <AuthProvider>
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route path="/definir-password" element={<DefinirPasswordPage />} />
        <Route element={<RequireAuth />}>
          <Route element={<OperacoesHubLayout />}>
            <Route element={<AppShell />}>
              <Route index element={<CentroOperacionalPage />} />
              <Route path="check-in" element={<CheckInPage />} />
              <Route path="em-entrega" element={<EmEntregaPage />} />
              <Route path="expedido" element={<ExpedidoPage />} />
              <Route path="encomendas" element={<EncomendasHubPage />} />
              <Route path="encomendas/:boStamp" element={<EncomendaDetailPage />} />
              <Route path="picking" element={<PickingPage />} />
              <Route path="expedicao" element={<ExpedicaoPage />} />
              <Route path="concluidas" element={<ConcluidasPage />} />
              <Route path="nao-entregues" element={<CortesQuantidadePage />} />
              <Route path="pendentes-picagem" element={<PendentesPicagemHubPage />} />
              {/* Pedidos Mobile: só em /operador (staff mobile), fora do portal de logística. */}
              <Route path="pedidos-mobile" element={<Navigate to={OPERADOR_PM_BASE} replace />} />
              <Route
                path="pedidos-mobile/:pedidoId"
                element={<Navigate to={OPERADOR_PM_BASE} replace />}
              />
              <Route path="cortes" element={<Navigate to="/nao-entregues" replace />} />
              <Route path="artigos" element={<Navigate to="/encomendas?vista=referencia" replace />} />
              <Route element={<RequireAdmin />}>
                <Route path="administracao" element={<AdministracaoLayout />}>
                  <Route index element={<Navigate to="utilizadores" replace />} />
                  <Route path="utilizadores" element={<AdminUtilizadoresPage />} />
                  <Route path="previsoes" element={<AdminPrevisoesPage />} />
                </Route>
              </Route>
            </Route>
          </Route>
          {/*
            path absoluto `/operador`: sob o pai App `path="/*"`, rotas relativas
            (`operador`) podem falhar o match → cai no `*` → `/` → `/login` sem returnUrl.
          */}
          <Route path="/operador" element={<OperadorShell />}>
            <Route index element={<Navigate to={OPERADOR_PM_BASE} replace />} />
            <Route
              path="pedidos-mobile"
              element={<PedidosMobileListPage listBasePath={OPERADOR_PM_BASE} />}
            />
            <Route
              path="pedidos-mobile/:pedidoId"
              element={<PedidosMobileDetailPage listBasePath={OPERADOR_PM_BASE} />}
            />
          </Route>
        </Route>
        <Route path="*" element={<PortalUnknownRedirect />} />
      </Routes>
    </AuthProvider>
  )
}

function AppChrome({ children }: { children: React.ReactNode }) {
  const { mode } = useColorMode()
  return (
    <>
      <CssBaseline />
      <GlobalStyles styles={{ ...getPortalScrollbarGlobalCss(mode) }} />
      {children}
    </>
  )
}

/** Portal/TV: viewport fixo. Cliente mobile: documento com scroll. */
function RouteOverflowStyles() {
  const { pathname } = useLocation()
  const scrollLivre =
    pathname.startsWith('/cliente') ||
    pathname.startsWith('/operador') ||
    pathname === '/tv' ||
    pathname === '/centro-tv'

  return (
    <GlobalStyles
      styles={
        scrollLivre
          ? {
              html: { height: 'auto', minHeight: '100%', overflowY: 'auto', overflowX: 'hidden' },
              body: { height: 'auto', minHeight: '100%', overflowY: 'auto', overflowX: 'hidden', margin: 0 },
              '#root': { height: 'auto', minHeight: '100%', overflow: 'visible' },
            }
          : {
              html: { height: '100%', overflow: 'hidden' },
              body: { height: '100%', overflow: 'hidden', margin: 0 },
              '#root': { height: '100%', overflow: 'hidden' },
            }
      }
    />
  )
}

const clienteDarkTheme = createAppTheme('dark')

function ClientePedidoFlowOrConsulta({ children }: { children: ReactNode }) {
  const { criacaoPedidosEnabled } = useClienteAuth()
  if (!criacaoPedidosEnabled) return <Navigate to="/cliente/consultar" replace />
  return <>{children}</>
}

function ClienteRoutes() {
  return (
    <ThemeProvider theme={clienteDarkTheme}>
      <ClienteAuthProvider>
        <Routes>
          <Route path="login" element={<ClienteLoginPage />} />
          <Route path="primeiro-acesso" element={<ClientePrimeiroAcessoPage />} />
          <Route path="recuperar" element={<ClienteRecuperarPage />} />
          <Route element={<RequireClienteAuth />}>
            <Route element={<ClienteShell />}>
              <Route index element={<ClienteHomePage />} />
              <Route path="consultar" element={<ClienteArtigoPage />} />
              <Route path="novo" element={<ClienteArtigoPage />} />
              <Route
                path="carrinho"
                element={
                  <ClientePedidoFlowOrConsulta>
                    <ClienteCarrinhoPage />
                  </ClientePedidoFlowOrConsulta>
                }
              />
              <Route
                path="pedidos/:bostamp"
                element={
                  <ClientePedidoFlowOrConsulta>
                    <ClientePedidoPage />
                  </ClientePedidoFlowOrConsulta>
                }
              />
            </Route>
          </Route>
          <Route path="*" element={<Navigate to="/cliente/login" replace />} />
        </Routes>
      </ClienteAuthProvider>
    </ThemeProvider>
  )
}

export default function App() {
  return (
    <ColorModeProvider>
      <LocalizationProvider dateAdapter={AdapterDayjs} adapterLocale="pt">
        <AppChrome>
          <BrowserRouter>
            <RouteOverflowStyles />
            <Routes>
              {/* Links públicos de parede — sem credenciais */}
              <Route path="/tv" element={<CentroTvPage />} />
              <Route path="/centro-tv" element={<CentroTvPage />} />
              <Route path="/cliente/*" element={<ClienteRoutes />} />
              <Route path="/*" element={<PortalRoutes />} />
            </Routes>
          </BrowserRouter>
        </AppChrome>
      </LocalizationProvider>
    </ColorModeProvider>
  )
}
