//Atualizacoes:
//2026.11.29 - Criado: relatorios de movimentacao do estoque do Firenet (EstoqueRel, rel01..rel04 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, FAMILIAS, GRUPOS, PRODUTOS } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaProdutos = { PRO_CODIGO: 'PRO_CODIGO', PRO_NOME: 'PRO_NOME' };
const mapaFamilias = { FAM_CODIGO: 'FAM_CODIGO', FAM_DESCRICAO: 'FAM_DESCRICAO' };
const mapaGrupos   = { GRU_CODIGO: 'GRU_CODIGO', GRU_DESCRICAO: 'GRU_DESCRICAO' };

// mesma ordem do EstoqueRel do Firenet. campo: o filtro habilitado em cada relatorio (as datas valem para todos).
const relatorios = [
    { value: 'rel01', label: 'Movimentação por número do documento', campo: 'documento' },
    { value: 'rel02', label: 'Movimentação no período por produto',  campo: 'produto' },
    { value: 'rel03', label: 'Movimentação no período por família',  campo: 'familia' },
    { value: 'rel04', label: 'Movimentação no período por grupo',    campo: 'grupo' },
];

function EstoqueRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/estoque', 'EstoqueRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        NUMDOCTO: '',
        PRO_CODIGO: '', PRO_NOME: '',
        FAM_CODIGO: '', FAM_DESCRICAO: '',
        GRU_CODIGO: '', GRU_DESCRICAO: '',
    });

    const campo = (relatorios.find(item => item.value === filtros.CODIGO) || relatorios[0]).campo;
    const desabilitar = (nome) => campo !== nome;

    function gerar() {
        // op = rel01..rel04 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            NUMDOCTO: desabilitar('documento') ? '' : filtros.NUMDOCTO,
            PRO_CODIGO: desabilitar('produto') ? '' : filtros.PRO_CODIGO,
            PRO_NOME: desabilitar('produto') ? '' : filtros.PRO_NOME,
            FAM_CODIGO: desabilitar('familia') ? '' : filtros.FAM_CODIGO,
            FAM_DESCRICAO: desabilitar('familia') ? '' : filtros.FAM_DESCRICAO,
            GRU_CODIGO: desabilitar('grupo') ? '' : filtros.GRU_CODIGO,
            GRU_DESCRICAO: desabilitar('grupo') ? '' : filtros.GRU_DESCRICAO,
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Estoque" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>

                <PettFieldText size="col-12" label="NÚMERO DO DOCUMENTO" name="NUMDOCTO" value={filtros.NUMDOCTO} set={setFiltros} disabled={desabilitar('documento')}/>

                <PettFieldLoc size="col-3" label="PRODUTO" name="PRO_CODIGO" value={filtros.PRO_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('produto')} onBlur={(e) => localizar(PRODUTOS, e.target.value, setFiltros, mapaProdutos)} disabled={desabilitar('produto')}/>
                <PettFieldText size="col-9" label="NOME PRODUTO" name="PRO_NOME" value={filtros.PRO_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="FAMÍLIA" name="FAM_CODIGO" value={filtros.FAM_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('familia')} onBlur={(e) => localizar(FAMILIAS, e.target.value, setFiltros, mapaFamilias)} disabled={desabilitar('familia')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO FAMÍLIA" name="FAM_DESCRICAO" value={filtros.FAM_DESCRICAO} readOnly disabled/>

                <PettFieldLoc size="col-3" label="GRUPO" name="GRU_CODIGO" value={filtros.GRU_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('grupo')} onBlur={(e) => localizar(GRUPOS, e.target.value, setFiltros, mapaGrupos)} disabled={desabilitar('grupo')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO GRUPO" name="GRU_DESCRICAO" value={filtros.GRU_DESCRICAO} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ProdutosLoc showModal={showLoc==='produto'} onCloseModal={(data) => fecharLoc(data, mapaProdutos)}/>
        <FamiliasLoc showModal={showLoc==='familia'} onCloseModal={(data) => fecharLoc(data, mapaFamilias)}/>
        <GruposLoc   showModal={showLoc==='grupo'}   onCloseModal={(data) => fecharLoc(data, mapaGrupos)}/>
    </>
}

export default EstoqueRel;
