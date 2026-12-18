//Atualizacoes:
//2026.12.18 - Criado a partir do SegurosRel do Firenet (rel01..rel04 de firenet/seguros): os filtros que o relatorio nao usa ficam desabilitados.
import { useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, FORNECEDORES, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectStatusSeguro, selectStatusTurma } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaClientes    = { SEG_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaSeguradoras = { SEG_SEGURADORA: 'FOR_CODIGO', FOR_NOME: 'FOR_NOME' };
const mapaVendedores  = { SEG_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// mesma ordem do ComboBox1 do SegurosRel do Firenet.
const relatorios = [
    { value: 'rel01', label: '01 - Seguros no período' },
    { value: 'rel02', label: '02 - Seguros por seguradora' },
    { value: 'rel03', label: '03 - Seguros por vendedor' },
    { value: 'rel04', label: '04 - Comissões no período' },
];

// ComboBox2 (data do seguro) e ComboBox3 (data da parcela, so nas comissoes).
const selectDataSeguro = [
    { value: 'EMISSAO', label: 'EMISSÃO' },
    { value: 'CADASTRO', label: 'CADASTRO' },
    { value: 'INICIO', label: 'INÍCIO' },
    { value: 'TERMINO', label: 'TÉRMINO' },
    { value: 'LEMBRETE', label: 'LEMBRETE' },
];

const selectDataParcela = [
    { value: 'VENCIMENTO', label: 'VENCIMENTO' },
    { value: 'PAGAMENTO', label: 'PAGAMENTO' },
    { value: 'RECEBIMENTO', label: 'RECEBIMENTO' },
];

const statusSeguros = [{ value: '', label: 'TODAS' }, ...selectStatusSeguro];
const statusParcelas = [{ value: '', label: 'TODAS' }, ...selectStatusTurma];

function SegurosRel(props) {
    const { showModal, onCloseModal, cliente, nomeCliente } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/seguros', 'SegurosRel imprimir');
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showSeguradorasLoc, setShowSeguradorasLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATA: 'EMISSAO',
        DATAPARCELA: 'VENCIMENTO',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        SEG_STATUS: '',
        SGP_STATUS: '',
        SEG_CLIENTE: '',
        CLI_NOME: '',
        SEG_SEGURADORA: '',
        FOR_NOME: '',
        SEG_VENDEDOR: '',
        VEN_NOME: '',
    });

    // abre com o cliente do seguro da tela, quando houver.
    useEffect(() => {
        if (showModal) setFiltros((prev) => ({ ...prev, SEG_CLIENTE: cliente || '', CLI_NOME: cliente ? (nomeCliente ?? '') : '' }));
        //eslint-disable-next-line
    }, [showModal]);

    const comissoes = filtros.CODIGO === 'rel04';

    function gerar() {
        // op = rel01..rel04 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            DATA: filtros.DATA,
            DATAPARCELA: filtros.DATAPARCELA,
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
            SEG_STATUS: comissoes ? '' : filtros.SEG_STATUS,
            SGP_STATUS: comissoes ? filtros.SGP_STATUS : '',
            SEG_CLIENTE: filtros.SEG_CLIENTE,
            CLI_NOME: filtros.CLI_NOME,
            SEG_SEGURADORA: comissoes ? '' : filtros.SEG_SEGURADORA,
            FOR_NOME: comissoes ? '' : filtros.FOR_NOME,
            SEG_VENDEDOR: filtros.SEG_VENDEDOR,
            VEN_NOME: filtros.VEN_NOME,
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Seguros" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDrop size="col-6" label="DATA DO SEGURO" name="DATA" value={filtros.DATA} set={setFiltros} options={selectDataSeguro} disabled={comissoes}/>
                <PettFieldDrop size="col-6" label="DATA DA PARCELA" name="DATAPARCELA" value={filtros.DATAPARCELA} set={setFiltros} options={selectDataParcela} disabled={!comissoes}/>
                <PettFieldDate size="col-6" label="DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-6" label="STATUS DO SEGURO" name="SEG_STATUS" value={filtros.SEG_STATUS} set={setFiltros} options={statusSeguros} disabled={comissoes}/>
                <PettFieldDrop size="col-6" label="STATUS DA PARCELA" name="SGP_STATUS" value={filtros.SGP_STATUS} set={setFiltros} options={statusParcelas} disabled={!comissoes}/>

                <PettFieldLoc size="col-3" label="CLIENTE" name="SEG_CLIENTE" value={filtros.SEG_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)}/>
                <PettFieldText size="col-9" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="SEGURADORA" name="SEG_SEGURADORA" value={filtros.SEG_SEGURADORA} set={setFiltros} keyfilter="int" onClick={() => setShowSeguradorasLoc(true)} onBlur={(e) => localizar(FORNECEDORES, e.target.value, setFiltros, mapaSeguradoras)} readOnly={comissoes} disabled={comissoes}/>
                <PettFieldText size="col-9" label="NOME SEGURADORA" name="FOR_NOME" value={filtros.FOR_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="VENDEDOR" name="SEG_VENDEDOR" value={filtros.SEG_VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)}/>
                <PettFieldText size="col-9" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaClientes); setShowClientesLoc(false); }}/>
        <FornecedoresLoc showModal={showSeguradorasLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaSeguradoras); setShowSeguradorasLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaVendedores); setShowVendedoresLoc(false); }}/>
    </>
}

export default SegurosRel;
