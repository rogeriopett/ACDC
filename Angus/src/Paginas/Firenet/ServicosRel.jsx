//Atualizacoes:
//2026.12.18 - Criado a partir do ServicosRel do Firenet (rel01..rel06 de firenet/servicos): os filtros que o relatorio nao usa
//             ficam desabilitados.
import { useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, PRODUTOS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectDataServico, selectStatusServicoRel } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaClientes  = { SER_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaProdutos  = { PRO_CODIGO: 'PRO_CODIGO', PRO_NOME: 'PRO_NOME' };
const mapaTecnicos  = { SER_TECNICO: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// mesma ordem do ComboBox2 do ServicosRel do Firenet.
const relatorios = [
    { value: 'rel01', label: '01 - Ordens de serviço por cliente' },
    { value: 'rel02', label: '02 - Ordens de serviço por cliente com valor analítico' },
    { value: 'rel03', label: '03 - Ordens de serviço por cliente com valor sintético' },
    { value: 'rel04', label: '04 - Ordens de serviço por técnico' },
    { value: 'rel05', label: '05 - Ordens de serviço por produto' },
    { value: 'rel06', label: '06 - Ordens de serviço por técnico com valor' },
];

function ServicosRel(props) {
    const { showModal, onCloseModal, cliente, nomeCliente } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/servicos', 'ServicosRel imprimir');
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showProdutosLoc, setShowProdutosLoc ] = useState(false);
    const [ showTecnicosLoc, setShowTecnicosLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATA: 'ENTRADA',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        STATUS: 'TODAS',
        SER_CLIENTE: '',
        CLI_NOME: '',
        SER_TECNICO: '',
        VEN_NOME: '',
        PRO_CODIGO: '',
        PRO_NOME: '',
        VALORINICIAL: '',
        VALORFINAL: '',
    });

    // abre com o cliente da OS da tela, quando houver.
    useEffect(() => {
        if (showModal) setFiltros((prev) => ({ ...prev, SER_CLIENTE: cliente || '', CLI_NOME: cliente ? (nomeCliente ?? '') : '' }));
        //eslint-disable-next-line
    }, [showModal]);

    const numero = Number(filtros.CODIGO.slice(3));
    const usaCliente = [1, 2, 3, 4].includes(numero);
    const usaTecnico = [1, 2, 3, 4, 6].includes(numero);
    const usaProduto = numero === 5;
    const usaValor   = [2, 3].includes(numero);

    function gerar() {
        // op = rel01..rel06 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            DATA: usaProduto ? 'ENTRADA' : filtros.DATA,
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
            STATUS: filtros.STATUS,
            SER_CLIENTE: usaCliente ? filtros.SER_CLIENTE : '',
            CLI_NOME: usaCliente ? filtros.CLI_NOME : '',
            SER_TECNICO: usaTecnico ? filtros.SER_TECNICO : '',
            VEN_NOME: usaTecnico ? filtros.VEN_NOME : '',
            PRO_CODIGO: usaProduto ? filtros.PRO_CODIGO : '',
            PRO_NOME: usaProduto ? filtros.PRO_NOME : '',
            VALORINICIAL: usaValor ? filtros.VALORINICIAL : '',
            VALORFINAL: usaValor ? filtros.VALORFINAL : '',
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Ordens de Serviço" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDrop size="col-6" label="DATA" name="DATA" value={filtros.DATA} set={setFiltros} options={selectDataServico} disabled={usaProduto}/>
                <PettFieldDrop size="col-6" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatusServicoRel}/>
                <PettFieldDate size="col-6" label="DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>

                <PettFieldLoc size="col-3" label="CLIENTE" name="SER_CLIENTE" value={filtros.SER_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)} readOnly={!usaCliente} disabled={!usaCliente}/>
                <PettFieldText size="col-9" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="TÉCNICO" name="SER_TECNICO" value={filtros.SER_TECNICO} set={setFiltros} keyfilter="int" onClick={() => setShowTecnicosLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaTecnicos)} readOnly={!usaTecnico} disabled={!usaTecnico}/>
                <PettFieldText size="col-9" label="NOME TÉCNICO" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="PRODUTO" name="PRO_CODIGO" value={filtros.PRO_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowProdutosLoc(true)} onBlur={(e) => localizar(PRODUTOS, e.target.value, setFiltros, mapaProdutos)} readOnly={!usaProduto} disabled={!usaProduto}/>
                <PettFieldText size="col-9" label="NOME PRODUTO" name="PRO_NOME" value={filtros.PRO_NOME} readOnly disabled/>
                <PettFieldMoney size="col-6" label="VALOR DE" name="VALORINICIAL" value={filtros.VALORINICIAL} set={setFiltros} readOnly={!usaValor} disabled={!usaValor}/>
                <PettFieldMoney size="col-6" label="VALOR ATÉ" name="VALORFINAL" value={filtros.VALORFINAL} set={setFiltros} readOnly={!usaValor} disabled={!usaValor}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaClientes); setShowClientesLoc(false); }}/>
        <ProdutosLoc showModal={showProdutosLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaProdutos); setShowProdutosLoc(false); }}/>
        <VendedoresLoc showModal={showTecnicosLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaTecnicos); setShowTecnicosLoc(false); }}/>
    </>
}

export default ServicosRel;
