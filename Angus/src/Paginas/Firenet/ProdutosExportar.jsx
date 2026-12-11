//Atualizacoes:
//2026.12.08 - Criado: exportar a tabela de produtos em CSV ou XLS (FormProdutosExportar do Firenet, op exportar de firenet/produtos).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { baixarBase64, tratarCatch } from '../../Funcoes';

// CheckListBox1 do Firenet (a ordem das colunas no arquivo e sempre esta).
const CAMPOS = [
    { name: 'BENEFICIO', label: 'Benefício' },
    { name: 'CEST', label: 'CEST' },
    { name: 'CLASSFISCAL', label: 'Classificação Fiscal' },
    { name: 'CODIGO', label: 'Código' },
    { name: 'CODIGOBARRAS', label: 'Código de Barras' },
    { name: 'COMPOEBASEICMS', label: 'Compõe Base' },
    { name: 'COMPOEBASEICMSST', label: 'Compõe Base ST' },
    { name: 'COMPOSTO', label: 'Composto' },
    { name: 'CSTCOFINS', label: 'CST COFINS' },
    { name: 'CSTICMS', label: 'CST ICMS' },
    { name: 'CSTIPI', label: 'CST IPI' },
    { name: 'CSTPIS', label: 'CST PIS' },
    { name: 'ENQUADRAMENTOIPI', label: 'Enquadramento IPI' },
    { name: 'ESTOQUEATUAL', label: 'Estoque Atual' },
    { name: 'ESTOQUEMIN', label: 'Estoque Mínimo' },
    { name: 'ESTOQUEMAX', label: 'Estoque Máximo' },
    { name: 'FAMILIA', label: 'Família' },
    { name: 'FCI', label: 'FCI' },
    { name: 'GRUPO', label: 'Grupo' },
    { name: 'INCENTIVOISS', label: 'Incentivo Fiscal' },
    { name: 'INDICADORISS', label: 'Indicador ISS' },
    { name: 'MARGEM', label: 'Margem (%)' },
    { name: 'MODICMS', label: 'Modalidade ICMS' },
    { name: 'MODICMSST', label: 'Modalidade ICMS ST' },
    { name: 'NOME', label: 'Nome' },
    { name: 'ORIGEM', label: 'Origem' },
    { name: 'PRECOCUSTO', label: 'Preço de Custo' },
    { name: 'PRECOVENDA', label: 'Preço de Venda' },
    { name: 'STATUS', label: 'Status' },
    { name: 'TIPO', label: 'Tipo (P ou S)' },
    { name: 'TIPOITEM', label: 'Tipo Produto' },
    { name: 'TIPOISS', label: 'Tipo Serviço' },
    { name: 'TOTALCUSTO', label: 'Total Custo' },
    { name: 'TOTALVENDA', label: 'Total Venda' },
    { name: 'UNIDADE', label: 'Unidade' },
];

// CheckListBox2 do Firenet: tipo do item (PRO_TIPOITEM).
const TIPOS = [
    '00 - MERCADORIA PARA REVENDA', '01 - MATERIA-PRIMA', '02 - EMBALAGEM', '03 - PRODUTO EM PROCESSO', '04 - PRODUTO ACABADO',
    '05 - SUBPRODUTO', '06 - PRODUTO INTERMEDIARIO', '07 - MATERIAL DE USO E CONSUMO', '08 - ATIVO IMOBILIZADO', '09 - SERVICOS',
    '10 - OUTROS INSUMOS', '99 - OUTROS',
].map(t => ({ name: 'T' + t.substring(0, 2), codigo: t.substring(0, 2), label: t }));

// marcados ao abrir, como no FormCreate do Firenet.
const CAMPOS_PADRAO = ['CLASSFISCAL', 'CODIGO', 'CODIGOBARRAS', 'MODICMS'];

function hojeIso() {
    const d = new Date();
    return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
}

// props: showModal, onCloseModal()
function ProdutosExportar(props) {
    const { showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ campos, setCampos ] = useState({});
    const [ tipos, setTipos ] = useState({});
    const [ opcoes, setOpcoes ] = useState({ DATABASE: '', SEMESTOQUE: false });
    const [ gerando, setGerando ] = useState(false);

    useEffect(() => {
        if (!showModal) return;
        setCampos(Object.fromEntries(CAMPOS.map(c => [c.name, CAMPOS_PADRAO.includes(c.name)])));
        setTipos(Object.fromEntries(TIPOS.map(t => [t.name, true])));
        setOpcoes({ DATABASE: hojeIso(), SEMESTOQUE: false });
    }, [showModal]);

    const todos = () => setCampos(Object.fromEntries(CAMPOS.map(c => [c.name, true])));
    const inverter = () => setCampos(prev => Object.fromEntries(CAMPOS.map(c => [c.name, !prev[c.name]])));

    async function exportar(formato) {
        if (!opcoes.DATABASE) { PettMensagem.aviso('Ooops!', 'Informe a Data Base.'); return; }
        const marcados = CAMPOS.filter(c => campos[c.name]).map(c => c.name);
        if (marcados.length === 0) { PettMensagem.aviso('Ooops!', 'Selecione os campos que deseja exportar.'); return; }
        setGerando(true);
        PettMensagem.carregando('Exportando...', 'Gerando o arquivo ' + formato + '...');
        try {
            const formData = new FormData();
            formData.set('op', 'exportar');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('FORMATO', formato);
            formData.set('DATABASE', opcoes.DATABASE);
            formData.set('SEMESTOQUE', opcoes.SEMESTOQUE ? 'S' : 'N');
            formData.set('CAMPOS', marcados.join(','));
            formData.set('TIPOS', TIPOS.filter(t => tipos[t.name]).map(t => t.codigo).join(','));
            const response = await Api.post('firenet/produtos', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            const r = response.data.msg;
            baixarBase64(r.ARQUIVO, r.NOME, r.TIPO);
            PettMensagem.sucesso('Yessss!', 'Arquivo gerado com ' + r.REGISTROS + ' produto(s).');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('ProdutosExportar exportar', error, logout);
        }
        setGerando(false);
    }

    return (
        <PettModal show={showModal} title="Exportar tabela de produtos" fechar={false} size="lg">
            <div className="row g-1 mb-1 align-items-end">
                <PettFieldDate size="col-md-4 col-6" label="ESTOQUE NA DATA BASE DE" name="DATABASE" value={opcoes.DATABASE} set={setOpcoes} disabled={gerando}/>
                <PettFieldCheck size="col-md-8 col-12" label="NÃO incluir produtos com estoque zerado ou negativo" name="SEMESTOQUE" value={!!opcoes.SEMESTOQUE} set={setOpcoes} disabled={gerando}/>
            </div>

            <div className="d-flex align-items-center gap-1 mt-3 mb-1">
                <strong className="me-auto">Campos</strong>
                <PettButton caption="Selecionar todos" icone="done" click={todos} disabled={gerando}/>
                <PettButton caption="Inverter seleção" icone="undo" click={inverter} disabled={gerando}/>
            </div>
            <div className="row g-1 mb-1">
                {CAMPOS.map(c => (
                    <PettFieldCheck key={c.name} size="col-lg-4 col-md-6 col-12" label={c.label} name={c.name} value={!!campos[c.name]} set={setCampos} disabled={gerando}/>
                ))}
            </div>

            <div className="mt-3 mb-1"><strong>Tipo do item</strong> <span className="small">(nenhum marcado = todos)</span></div>
            <div className="row g-1 mb-1">
                {TIPOS.map(t => (
                    <PettFieldCheck key={t.name} size="col-md-6 col-12" label={t.label} name={t.name} value={!!tipos[t.name]} set={setTipos} disabled={gerando}/>
                ))}
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Exportar .CSV" icone="download1" click={() => exportar('CSV')} disabled={gerando}/>
                    <PettButton caption="Exportar .XLS" icone="download1" click={() => exportar('XLS')} disabled={gerando}/>
                    <PettButton caption="Fechar" icone="cancel" click={onCloseModal} disabled={gerando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default ProdutosExportar;
