import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  Alert,
  Autocomplete,
  Box,
  Button,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  FormControl,
  FormControlLabel,
  IconButton,
  InputLabel,
  MenuItem,
  Paper,
  Select,
  Switch,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow,
  TextField,
  Tooltip,
  Typography,
} from '@mui/material'
import DeleteOutlineIcon from '@mui/icons-material/DeleteOutline'
import InfoOutlinedIcon from '@mui/icons-material/InfoOutlined'
import {
  api,
  type PrevisaoArtigoSugestao,
  type PrevisaoEntradaDetalhe,
} from '../../shared/api'
import { labels } from '../../shared/i18n/labels'
import { PortalEmptyState } from '../centro/portalChrome'

function fmtQty(n: number) {
  return new Intl.NumberFormat('pt-PT', { maximumFractionDigits: 2 }).format(n)
}

function labelSugestao(a: PrevisaoArtigoSugestao) {
  return [a.ref.trim(), a.design.trim()].filter(Boolean).join(' · ')
}

/** Ultrapassada: Disponível negativo (alocado > previsto). */
function isUltrapassada(quantidadeDisponivel: number) {
  return quantidadeDisponivel < 0
}

function containsCi(hay: string, needle: string) {
  const n = needle.trim().toLowerCase()
  if (!n) return true
  return hay.toLowerCase().includes(n)
}

type LinhaDraft = {
  key: string
  ref: string
  cor: string
  design: string
  origem: string
  sfOrigem: string
  quantidadePrevista: string
  quantidadeAlocada: number
  quantidadeDisponivel: number
  /** Assinalada após «Actualizar de encomendas» (rascunho). */
  proposta?: boolean
}

function mapLinhas(d: PrevisaoEntradaDetalhe): LinhaDraft[] {
  return d.linhas.map((l, i) => ({
    key: `${l.ref}|${l.cor}|${i}`,
    ref: l.ref,
    cor: l.cor ?? '',
    design: l.design,
    origem: l.origem ?? '',
    sfOrigem: (l.sfOrigem ?? '').trim(),
    quantidadePrevista: String(l.quantidadePrevista),
    quantidadeAlocada: l.quantidadeAlocada,
    quantidadeDisponivel: l.quantidadeDisponivel,
  }))
}

function chaveRefCor(ref: string, cor: string) {
  return `${ref.trim().toLowerCase()}|${cor}`
}

export function PrevisoesEntradaPanel() {
  const [cabecalho, setCabecalho] = useState<PrevisaoEntradaDetalhe | null>(null)
  const [linhas, setLinhas] = useState<LinhaDraft[]>([])
  const [loading, setLoading] = useState(true)
  const [erro, setErro] = useState<string | null>(null)
  const [ok, setOk] = useState<string | null>(null)
  const [guardando, setGuardando] = useState(false)
  const [dirty, setDirty] = useState(false)
  const [atualizandoLinhas, setAtualizandoLinhas] = useState(false)
  const [confirmAtualizar, setConfirmAtualizar] = useState(false)

  const [artigoInput, setArtigoInput] = useState('')
  const [sugestoes, setSugestoes] = useState<PrevisaoArtigoSugestao[]>([])
  const [loadingSug, setLoadingSug] = useState(false)
  const [coresPorRef, setCoresPorRef] = useState<Record<string, string[]>>({})

  const [filtroRef, setFiltroRef] = useState('')
  const [filtroCor, setFiltroCor] = useState('')
  const [filtroDesign, setFiltroDesign] = useState('')
  const [filtroSfOrigem, setFiltroSfOrigem] = useState('')
  const [filtroUltrapassadas, setFiltroUltrapassadas] = useState(false)

  const carregarCores = useCallback(async (ref: string) => {
    const r = ref.trim()
    if (!r) return
    setCoresPorRef((prev) => {
      if (prev[r]) return prev
      return prev
    })
    try {
      const items = await api.previsoesEntradaSugestoesCores(r)
      setCoresPorRef((prev) => {
        if (prev[r]) return prev
        return { ...prev, [r]: items.map((i) => i.cor) }
      })
    } catch {
      /* sugestões opcionais */
    }
  }, [])

  const aplicarDetalhe = useCallback(
    (d: PrevisaoEntradaDetalhe) => {
      setCabecalho(d)
      setLinhas(mapLinhas(d))
      setDirty(false)
      for (const l of d.linhas) {
        void carregarCores(l.ref)
      }
    },
    [carregarCores],
  )

  const carregar = useCallback(async () => {
    setLoading(true)
    setErro(null)
    try {
      const d = await api.previsoesEntradaAtual()
      aplicarDetalhe(d)
    } catch (e) {
      setErro(e instanceof Error ? e.message : labels.erroGenerico)
      setCabecalho(null)
      setLinhas([])
    } finally {
      setLoading(false)
    }
  }, [aplicarDetalhe])

  useEffect(() => {
    void carregar()
  }, [carregar])

  useEffect(() => {
    const q = artigoInput.trim()
    if (q.length < 1) {
      setSugestoes([])
      return
    }
    let cancelled = false
    const t = window.setTimeout(() => {
      setLoadingSug(true)
      void api
        .previsoesEntradaSugestoes(q)
        .then((items) => {
          if (!cancelled) setSugestoes(items)
        })
        .catch(() => {
          if (!cancelled) setSugestoes([])
        })
        .finally(() => {
          if (!cancelled) setLoadingSug(false)
        })
    }, 250)
    return () => {
      cancelled = true
      window.clearTimeout(t)
    }
  }, [artigoInput])

  const opcoesSfOrigem = useMemo(() => {
    const set = new Set<string>()
    for (const l of linhas) {
      const v = l.sfOrigem.trim()
      if (v) set.add(v)
    }
    return Array.from(set).sort((a, b) => a.localeCompare(b, 'pt'))
  }, [linhas])

  const filtrosActivos =
    Boolean(filtroRef.trim()) ||
    Boolean(filtroCor.trim()) ||
    Boolean(filtroDesign.trim()) ||
    Boolean(filtroSfOrigem) ||
    filtroUltrapassadas

  const linhasVisiveis = useMemo(
    () =>
      linhas.filter((l) => {
        if (!containsCi(l.ref, filtroRef)) return false
        if (!containsCi(l.cor, filtroCor)) return false
        if (!containsCi(l.design, filtroDesign)) return false
        if (filtroSfOrigem && l.sfOrigem.trim() !== filtroSfOrigem) return false
        if (filtroUltrapassadas && !isUltrapassada(l.quantidadeDisponivel)) return false
        return true
      }),
    [linhas, filtroRef, filtroCor, filtroDesign, filtroSfOrigem, filtroUltrapassadas],
  )

  function limparFiltros() {
    setFiltroRef('')
    setFiltroCor('')
    setFiltroDesign('')
    setFiltroSfOrigem('')
    setFiltroUltrapassadas(false)
  }

  function adicionarArtigo(a: PrevisaoArtigoSugestao | null) {
    if (!a?.ref.trim()) return
    const ref = a.ref.trim()
    if (linhas.some((l) => l.ref.toLowerCase() === ref.toLowerCase() && l.cor === '')) {
      setErro(labels.previsaoArtigoDuplicado)
      return
    }
    setErro(null)
    setLinhas((prev) => [
      ...prev,
      {
        key: `${ref}||${Date.now()}`,
        ref,
        cor: '',
        design: a.design.trim(),
        origem: '',
        sfOrigem: '',
        quantidadePrevista: '0',
        quantidadeAlocada: 0,
        quantidadeDisponivel: 0,
      },
    ])
    setDirty(true)
    setArtigoInput('')
    setSugestoes([])
    void carregarCores(ref)
  }

  function removerLinha(key: string) {
    setLinhas((prev) => prev.filter((l) => l.key !== key))
    setDirty(true)
  }

  function patchLinha(key: string, patch: Partial<LinhaDraft>) {
    setLinhas((prev) => prev.map((l) => (l.key === key ? { ...l, ...patch } : l)))
    setDirty(true)
  }

  function setQty(key: string, value: string) {
    patchLinha(key, { quantidadePrevista: value })
  }

  function setCor(key: string, value: string) {
    setLinhas((prev) => {
      const target = prev.find((l) => l.key === key)
      if (!target) return prev
      const cor = value
      const duplicada = prev.some(
        (l) =>
          l.key !== key &&
          l.ref.toLowerCase() === target.ref.toLowerCase() &&
          l.cor === cor,
      )
      if (duplicada) {
        setErro(labels.previsaoArtigoDuplicado)
        return prev
      }
      setErro(null)
      return prev.map((l) => (l.key === key ? { ...l, cor } : l))
    })
    setDirty(true)
  }

  async function guardar() {
    if (!cabecalho) return
    const keys = new Set<string>()
    for (const l of linhas) {
      const k = `${l.ref.toLowerCase()}|${l.cor}`
      if (keys.has(k)) {
        setErro(labels.previsaoArtigoDuplicado)
        return
      }
      keys.add(k)
    }
    setGuardando(true)
    setErro(null)
    setOk(null)
    try {
      const payload = linhas.map((l) => {
        const n = Number(String(l.quantidadePrevista).replace(',', '.'))
        return {
          ref: l.ref,
          cor: l.cor,
          origem: l.origem,
          quantidadePrevista: Number.isFinite(n) && n >= 0 ? n : 0,
        }
      })
      const saved = await api.previsoesEntradaGuardar(cabecalho.id, { linhas: payload })
      aplicarDetalhe(saved)
      setOk(labels.previsaoGuardadaOk)
    } catch (e) {
      setErro(e instanceof Error ? e.message : labels.erroGenerico)
    } finally {
      setGuardando(false)
    }
  }

  async function atualizarLinhasDeEncomendas(modo: 'zeros' | 'todas') {
    if (!cabecalho || dirty) return
    setConfirmAtualizar(false)
    setAtualizandoLinhas(true)
    setErro(null)
    setOk(null)
    try {
      const res = await api.previsoesEntradaAtualizarLinhas(cabecalho.id, modo, true)
      const propostas = res.propostas ?? []
      const n = res.linhasAdicionadas ?? propostas.filter((p) => p.nova).length
      const u =
        res.linhasActualizadas ?? propostas.filter((p) => !p.nova).length

      if (propostas.length === 0) {
        setOk(labels.previsaoAtualizarLinhasNenhuma)
        return
      }

      setLinhas((prev) => {
        const byKey = new Map(prev.map((l) => [chaveRefCor(l.ref, l.cor), l]))
        const next = prev.map((l) => ({ ...l, proposta: false }))
        const added: LinhaDraft[] = []

        for (const p of propostas) {
          const k = chaveRefCor(p.ref, p.cor)
          const qty = String(p.quantidadeProposta)
          const existing = byKey.get(k)
          if (existing) {
            const idx = next.findIndex((l) => l.key === existing.key)
            if (idx >= 0) {
              const aloc = next[idx].quantidadeAlocada
              const q = Number(qty.replace(',', '.'))
              next[idx] = {
                ...next[idx],
                quantidadePrevista: qty,
                quantidadeDisponivel: (Number.isFinite(q) ? q : 0) - aloc,
                design: p.design?.trim() || next[idx].design,
                proposta: true,
              }
            }
          } else {
            const q = Number(qty.replace(',', '.'))
            const row: LinhaDraft = {
              key: `${p.ref}|${p.cor}|new-${Date.now()}-${added.length}`,
              ref: p.ref.trim(),
              cor: p.cor ?? '',
              design: (p.design ?? '').trim(),
              origem: '',
              sfOrigem: '',
              quantidadePrevista: qty,
              quantidadeAlocada: 0,
              quantidadeDisponivel: Number.isFinite(q) ? q : 0,
              proposta: true,
            }
            byKey.set(k, row)
            added.push(row)
          }
        }
        return [...next, ...added]
      })
      setDirty(true)
      setOk(
        labels.previsaoAtualizarLinhasOk
          .replace('{n}', String(n))
          .replace('{u}', String(u)),
      )
    } catch (e) {
      setErro(e instanceof Error ? e.message : labels.erroGenerico)
    } finally {
      setAtualizandoLinhas(false)
    }
  }

  if (loading) {
    return (
      <Box display="flex" justifyContent="center" py={6}>
        <CircularProgress />
      </Box>
    )
  }

  return (
    <Box>
      {erro && (
        <Alert severity="error" sx={{ mb: 2 }} onClose={() => setErro(null)}>
          {erro}
        </Alert>
      )}
      {ok && (
        <Alert severity="success" sx={{ mb: 2 }} onClose={() => setOk(null)}>
          {ok}
        </Alert>
      )}

      <Box display="flex" alignItems="center" gap={1.5} mb={1} flexWrap="wrap">
        <Typography variant="h6" fontWeight={700}>
          {labels.previsoesEntrada}
        </Typography>
      </Box>
      <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
        {labels.previsoesEntradaHint}
      </Typography>

      <Box display="flex" gap={2} mb={2} flexWrap="wrap" alignItems="center">
        <Autocomplete
          sx={{ minWidth: 320, flex: 1 }}
          options={sugestoes}
          loading={loadingSug}
          inputValue={artigoInput}
          onInputChange={(_, v) => setArtigoInput(v)}
          onChange={(_, v) => adicionarArtigo(v)}
          getOptionLabel={labelSugestao}
          isOptionEqualToValue={(a, b) => a.ref === b.ref}
          noOptionsText={
            artigoInput.trim() ? labels.previsaoSemSugestoes : labels.previsaoEscreverPesquisa
          }
          renderInput={(params) => (
            <TextField
              {...params}
              size="small"
              label={labels.previsaoAdicionarArtigo}
              placeholder="Referência ou designação…"
            />
          )}
        />
        <Button
          variant="contained"
          onClick={() => void guardar()}
          disabled={!cabecalho || guardando || !dirty}
        >
          {labels.previsaoGuardar}
        </Button>
        <Tooltip title={labels.previsaoAtualizarLinhasHint}>
          <span>
            <Button
              variant="outlined"
              onClick={() => setConfirmAtualizar(true)}
              disabled={!cabecalho || guardando || atualizandoLinhas || dirty}
            >
              {atualizandoLinhas ? (
                <CircularProgress size={18} color="inherit" />
              ) : (
                labels.previsaoAtualizarLinhas
              )}
            </Button>
          </span>
        </Tooltip>
      </Box>

      <Dialog
        open={confirmAtualizar}
        onClose={() => !atualizandoLinhas && setConfirmAtualizar(false)}
        aria-labelledby="atualizar-encomendas-titulo"
      >
        <DialogTitle id="atualizar-encomendas-titulo">
          {labels.previsaoAtualizarLinhasTitulo}
        </DialogTitle>
        <DialogContent>
          <DialogContentText sx={{ mb: 2 }}>
            {labels.previsaoAtualizarLinhasMsg}
          </DialogContentText>
          <Box display="flex" flexDirection="column" gap={1.5}>
            <Button
              variant="outlined"
              disabled={atualizandoLinhas}
              onClick={() => void atualizarLinhasDeEncomendas('zeros')}
              sx={{ justifyContent: 'flex-start', textAlign: 'left', py: 1.25 }}
            >
              <Box>
                <Typography variant="body2" fontWeight={600}>
                  {labels.previsaoAtualizarModoZeros}
                </Typography>
                <Typography variant="caption" color="text.secondary" display="block">
                  {labels.previsaoAtualizarModoZerosHint}
                </Typography>
              </Box>
            </Button>
            <Button
              variant="contained"
              disabled={atualizandoLinhas}
              onClick={() => void atualizarLinhasDeEncomendas('todas')}
              sx={{ justifyContent: 'flex-start', textAlign: 'left', py: 1.25 }}
            >
              <Box>
                <Typography variant="body2" fontWeight={600}>
                  {labels.previsaoAtualizarModoTodas}
                </Typography>
                <Typography
                  variant="caption"
                  display="block"
                  sx={{ opacity: 0.85 }}
                >
                  {labels.previsaoAtualizarModoTodasHint}
                </Typography>
              </Box>
            </Button>
          </Box>
        </DialogContent>
        <DialogActions>
          <Button disabled={atualizandoLinhas} onClick={() => setConfirmAtualizar(false)}>
            {labels.cancelar}
          </Button>
        </DialogActions>
      </Dialog>

      <Paper variant="outlined" sx={{ p: 1.5, mb: 2 }}>
        <Box display="flex" gap={1.5} flexWrap="wrap" alignItems="center">
          <TextField
            size="small"
            label={labels.previsaoFiltroRef}
            value={filtroRef}
            onChange={(e) => setFiltroRef(e.target.value)}
            sx={{ width: 140 }}
          />
          <TextField
            size="small"
            label={labels.previsaoFiltroCor}
            value={filtroCor}
            onChange={(e) => setFiltroCor(e.target.value)}
            sx={{ width: 120 }}
          />
          <TextField
            size="small"
            label={labels.previsaoFiltroDesign}
            value={filtroDesign}
            onChange={(e) => setFiltroDesign(e.target.value)}
            sx={{ width: 180 }}
          />
          <FormControl size="small" sx={{ minWidth: 160 }}>
            <InputLabel id="filtro-sf-origem-label">{labels.previsaoFiltroSfOrigem}</InputLabel>
            <Select
              labelId="filtro-sf-origem-label"
              label={labels.previsaoFiltroSfOrigem}
              value={filtroSfOrigem}
              onChange={(e) => setFiltroSfOrigem(String(e.target.value))}
            >
              <MenuItem value="">{labels.previsaoFiltroSfOrigemTodos}</MenuItem>
              {opcoesSfOrigem.map((v) => (
                <MenuItem key={v} value={v}>
                  {v}
                </MenuItem>
              ))}
            </Select>
          </FormControl>
          <Tooltip title={labels.previsaoUltrapassadaTooltip}>
            <FormControlLabel
              control={
                <Switch
                  size="small"
                  checked={filtroUltrapassadas}
                  onChange={(e) => setFiltroUltrapassadas(e.target.checked)}
                />
              }
              label={labels.previsaoFiltroUltrapassadas}
            />
          </Tooltip>
          {filtrosActivos && (
            <Button size="small" onClick={limparFiltros}>
              {labels.previsaoFiltroLimpar}
            </Button>
          )}
          <Typography variant="caption" color="text.secondary" sx={{ ml: 'auto' }}>
            {linhasVisiveis.length}/{linhas.length}
          </Typography>
        </Box>
      </Paper>

      <Paper>
        <Table size="small">
          <TableHead>
            <TableRow>
              <TableCell>{labels.previsaoColRef}</TableCell>
              <TableCell sx={{ width: 140 }}>{labels.previsaoColCor}</TableCell>
              <TableCell>{labels.previsaoColDesign}</TableCell>
              <TableCell align="right" sx={{ width: 120 }}>
                {labels.previsaoColQty}
              </TableCell>
              <TableCell align="right" sx={{ width: 110 }}>
                <Box
                  component="span"
                  display="inline-flex"
                  alignItems="center"
                  justifyContent="flex-end"
                  gap={0.5}
                >
                  {labels.previsaoColAlocado}
                  <Tooltip title={labels.previsaoAlocadoTooltip}>
                    <InfoOutlinedIcon
                      fontSize="inherit"
                      sx={{ fontSize: 14, color: 'text.secondary' }}
                      aria-label={labels.previsaoAlocadoTooltip}
                    />
                  </Tooltip>
                </Box>
              </TableCell>
              <TableCell align="right" sx={{ width: 110 }}>
                {labels.previsaoColDisponivel}
              </TableCell>
              <TableCell align="right" sx={{ width: 56 }} />
            </TableRow>
          </TableHead>
          <TableBody>
            {linhas.length === 0 ? (
              <TableRow>
                <TableCell colSpan={7}>
                  <PortalEmptyState message={labels.previsaoSemLinhas} />
                </TableCell>
              </TableRow>
            ) : linhasVisiveis.length === 0 ? (
              <TableRow>
                <TableCell colSpan={7}>
                  <PortalEmptyState message={labels.previsaoSemLinhasFiltro} />
                </TableCell>
              </TableRow>
            ) : (
              linhasVisiveis.map((l) => {
                const corOpts = coresPorRef[l.ref] ?? []
                const options =
                  l.cor && !corOpts.includes(l.cor) ? [...corOpts, l.cor] : corOpts
                return (
                  <TableRow
                    key={l.key}
                    hover
                    sx={
                      l.proposta
                        ? {
                            boxShadow: (t) =>
                              `inset 3px 0 0 ${t.palette.warning.main}`,
                            bgcolor: (t) =>
                              t.palette.mode === 'dark'
                                ? 'rgba(33, 150, 243, 0.08)'
                                : 'rgba(33, 150, 243, 0.06)',
                          }
                        : undefined
                    }
                  >
                    <TableCell>{l.ref}</TableCell>
                    <TableCell>
                      <Autocomplete
                        size="small"
                        freeSolo
                        options={options}
                        value={l.cor}
                        onOpen={() => void carregarCores(l.ref)}
                        onChange={(_, v) => setCor(l.key, v ?? '')}
                        onInputChange={(_, v, reason) => {
                          if (reason === 'input') setCor(l.key, v)
                        }}
                        getOptionLabel={(o) =>
                          o === '' ? labels.previsaoCorPlaceholder : o
                        }
                        renderOption={(props, option) => (
                          <li {...props} key={option === '' ? '__blank__' : option}>
                            {option === '' ? labels.previsaoCorPlaceholder : option}
                          </li>
                        )}
                        renderInput={(params) => (
                          <TextField
                            {...params}
                            placeholder={labels.previsaoCorPlaceholder}
                          />
                        )}
                        sx={{ minWidth: 120 }}
                      />
                    </TableCell>
                    <TableCell>{l.design || '—'}</TableCell>
                    <TableCell align="right">
                      <TextField
                        size="small"
                        value={l.quantidadePrevista}
                        onChange={(e) => setQty(l.key, e.target.value)}
                        inputProps={{
                          inputMode: 'decimal',
                          style: { textAlign: 'right' },
                        }}
                        sx={{ width: 110 }}
                      />
                    </TableCell>
                    <TableCell align="right">{fmtQty(l.quantidadeAlocada)}</TableCell>
                    <TableCell align="right">{fmtQty(l.quantidadeDisponivel)}</TableCell>
                    <TableCell align="right">
                      <IconButton
                        size="small"
                        aria-label={labels.previsaoRemover}
                        onClick={() => removerLinha(l.key)}
                      >
                        <DeleteOutlineIcon fontSize="small" />
                      </IconButton>
                    </TableCell>
                  </TableRow>
                )
              })
            )}
          </TableBody>
        </Table>
      </Paper>
    </Box>
  )
}
