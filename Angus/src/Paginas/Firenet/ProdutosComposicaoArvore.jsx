//Atualizacoes:
//2026.12.08 - Criado a partir do FormProdutosCompTree do Firenet (Composicao do Produto): a arvore da composicao (op composicaoarvore),
//             expandir/recolher os compostos e alternar o Baixar da linha (op composicaobaixar).
//2026.12.08 - Usa o componente Arvore (linhas-guia, animacao, teclado e pesquisa) e os detalhes em PettFieldView.
//2026.12.08 - Quantidade numa coluna de largura minima (arvore-extra-coluna): badges e quantidades alinhados entre as linhas.
//2026.12.08 - Icones: opened_folder no produto e nos compostos, brick nos simples.
import { useContext, useEffect, useMemo, useRef, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import Arvore from '../../Componentes/Arvore/Arvore';
import { formatarMoedaStr, tratarCatch } from '../../Funcoes';

const numero = (v, casas = 4) => Number(v ?? 0).toLocaleString('pt-BR', { minimumFractionDigits: 0, maximumFractionDigits: casas });

// lista da op composicaoarvore (pai antes dos filhos, com NIVEL a partir de 1) -> nos da Arvore, com o produto como raiz.
function montarNos(dados) {
    if (!dados) return [];
    const p = dados.PRODUTO;
    const raiz = {
        id: 'raiz', rotulo: p.PRO_CODIGO + ' - ' + p.PRO_NOME, descricao: 'Custo da composição: ' + formatarMoedaStr(p.PRO_PRECOCUSTOCOMP ?? 0),
        icone: 'opened_folder', filhos: [], dados: { ...p, NIVEL: 0, QUANTIDADE: 1, PRC_BAIXAR: '' },
    };
    const pilha = [ raiz ];   // pilha[n] = ultimo no do nivel n
    (dados.ITENS ?? []).forEach((item, i) => {
        const composto = item.PRO_COMPOSTO === 'S';
        const no = {
            id: 'l' + i,
            rotulo: item.PRO_CODIGO + ' - ' + item.PRO_NOME,
            descricao: composto ? 'Composto · custo comp. ' + formatarMoedaStr(item.PRO_PRECOCUSTOCOMP) : 'Custo ' + formatarMoedaStr(item.PRO_PRECOCUSTO),
            icone: composto ? 'opened_folder' : 'brick',
            extra: <>
                {item.PRC_BAIXAR === 'N' ? <PettBadge variant="orange" outline>NÃO BAIXA</PettBadge> : null}
                <span className="arvore-extra-coluna">{numero(item.QUANTIDADE)} {item.PRO_UNIDADE}</span>
            </>,
            filhos: [],
            dados: item,
        };
        pilha.length = item.NIVEL;           // descarta os niveis mais fundos que o pai deste item
        (pilha[item.NIVEL - 1] ?? raiz).filhos.push(no);
        pilha[item.NIVEL] = no;
    });
    return [ raiz ];
}

// props: produto ({ PRO_CODIGO, PRO_NOME }), showModal, onCloseModal()
function ProdutosComposicaoArvore(props) {
    const { produto, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ dados, setDados ] = useState(null);      // { PRODUTO, ITENS: [{ NIVEL, PRC_CODIGO, PRO_CODIGO, ... }] }
    const [ selecionado, setSelecionado ] = useState('raiz');
    const [ pesquisa, setPesquisa ] = useState({ TEXTO: '' });
    const arvore = useRef(null);

    async function chamar(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('PRO_CODIGO', produto.PRO_CODIGO);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('firenet/produtos', formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch('ProdutosComposicaoArvore ' + op, error, logout);
            return null;
        }
    }

    useEffect(() => {
        if (showModal && produto?.PRO_CODIGO) {
            setDados(null);
            setSelecionado('raiz');
            setPesquisa({ TEXTO: '' });
            (async () => {
                const r = await chamar('composicaoarvore');
                if (r) setDados(r.msg);
            })();
        }
        //eslint-disable-next-line
    }, [showModal, produto?.PRO_CODIGO]);

    const nos = useMemo(() => montarNos(dados), [dados]);

    // dados do no selecionado (procura na arvore montada).
    const sel = useMemo(() => {
        const procurar = (lista) => {
            for (const no of lista) {
                if (no.id === selecionado) return no.dados;
                const r = procurar(no.filhos ?? []);
                if (r) return r;
            }
            return null;
        };
        return procurar(nos);
    }, [nos, selecionado]);

    async function baixar() {
        const r = await chamar('composicaobaixar', { PRC_CODIGO: sel.PRC_CODIGO });
        if (r) setDados(prev => ({ ...prev, ITENS: prev.ITENS.map(x => x.PRC_CODIGO === sel.PRC_CODIGO ? { ...x, PRC_BAIXAR: x.PRC_BAIXAR === 'S' ? 'N' : 'S' } : x) }));
    }

    const ehItem = sel && sel.NIVEL > 0;

    return (
        <PettModal show={showModal} title="Composição do Produto" size="lg" position="top" fechar={false}>
            <div className="d-flex flex-wrap align-items-end gap-1 mb-2">
                <PettFieldText size="flex-grow-1" label="PESQUISAR NA COMPOSIÇÃO" name="TEXTO" value={pesquisa.TEXTO} set={setPesquisa}/>
                <PettButton caption="Expandir todos" icone="chevron_down" click={() => arvore.current?.expandirTodos()}/>
                <PettButton caption="Recolher todos" icone="chevron_up" click={() => arvore.current?.recolherTodos()}/>
            </div>

            <Arvore ref={arvore} nos={nos} selecionado={selecionado} onSelecionar={(no) => setSelecionado(no.id)} filtro={pesquisa.TEXTO}
                altura="45vh" className="mb-3" vazio={dados ? 'Composição vazia.' : 'Carregando...'}/>

            {sel ? (
                <PettFieldGroup>
                    <PettFieldView size="col-md-2 col-4" label="CÓDIGO" value={sel.PRO_CODIGO}/>
                    <PettFieldView size="col-md-6 col-8" label="PRODUTO" value={sel.PRO_NOME}/>
                    <PettFieldView size="col-md-2 col-4" label="UNIDADE" value={sel.PRO_UNIDADE}/>
                    <PettFieldView size="col-md-2 col-4" label="COMPOSTO" value={sel.PRO_COMPOSTO === 'S' ? 'SIM' : 'NÃO'}/>
                    <PettFieldView size="col-md-2 col-4" label="QUANTIDADE" value={numero(sel.QUANTIDADE)}/>
                    <PettFieldView size="col-md-3 col-4" label="PREÇO CUSTO" value={formatarMoedaStr(sel.PRO_PRECOCUSTO ?? 0)}/>
                    <PettFieldView size="col-md-3 col-4" label="CUSTO COMP." value={formatarMoedaStr(sel.PRO_PRECOCUSTOCOMP ?? 0)}/>
                    <PettFieldView size="col-md-2 col-4" label="QTDE × CUSTO" value={ehItem ? formatarMoedaStr(sel.CUSTOTOTAL) : ''}/>
                    <PettFieldView size="col-md-2 col-4" label="BAIXAR">
                        {ehItem
                            ? <span className="d-inline-flex align-items-center gap-1">
                                <PettBadge variant={sel.PRC_BAIXAR === 'S' ? 'green' : 'orange'}>{sel.PRC_BAIXAR === 'S' ? 'SIM' : 'NÃO'}</PettBadge>
                                <PettButton caption="Alternar" icone="undo" click={baixar} size="sm"/>
                              </span>
                            : null}
                    </PettFieldView>
                </PettFieldGroup>
            ) : null}

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default ProdutosComposicaoArvore;
