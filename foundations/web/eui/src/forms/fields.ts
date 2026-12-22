import { useBlueLocale } from '../core/locale'
import { computed, defineComponent, h, useId, type Component, type PropType } from 'vue'
import { useFormField } from '../composables/useFormField'
import { Checkbox } from '../ui/checkbox'
import { Input } from '../ui/input'
import { Label } from '../ui/label'
import { Switch } from '../ui/switch'
import { Textarea } from '../ui/textarea'
import { X } from 'lucide-vue-next'
import { Button } from '../ui/button'

/** 表单内将标签、校验消息与实际输入控件关联。 */
export function useFieldAttrs() {
  const field = useFormField()
  return computed(() => ({
    id: field?.formItemId,
    name: field?.name,
    'aria-invalid': !!field?.error.value,
    'aria-describedby': field?.error.value ? field.formMessageId : undefined,
  }))
}

function toggle(name: string, control: Component) {
  return defineComponent({
    name, inheritAttrs: false,
    props: { modelValue: Boolean, label: String },
    emits: { 'update:modelValue': (_value: boolean) => true, change: (_value: boolean) => true },
    setup(props, { attrs, emit }) {
      const field = useFieldAttrs()
      const fallback = useId()
      function update(value: boolean | 'indeterminate') {
        const checked = value === true
        emit('update:modelValue', checked)
        emit('change', checked)
      }
      return () => {
        const id = String(attrs.id ?? field.value.id ?? fallback)
        const input = h(control, { ...field.value, ...attrs, id, modelValue: props.modelValue, 'onUpdate:modelValue': update })
        if (!props.label) return input
        return h('div', { class: 'flex items-center gap-2' }, [
          input, h(Label, { for: id }, () => props.label),
        ])
      }
    },
  })
}

/** 布尔开关，label 作为可点击标签。 */
export const ESwitch = toggle('ESwitch', Switch)
/** 单个布尔复选框，label 作为可点击标签。 */
export const ECheckbox = toggle('ECheckbox', Checkbox)

/** 原生多行输入，继承字段关联和文本属性。 */
export const ETextarea = defineComponent({
  name: 'ETextarea', inheritAttrs: false,
  props: { modelValue: String },
  emits: ['update:modelValue'],
  setup(props, { attrs, emit }) {
    const field = useFieldAttrs()
    return () => h(Textarea, { ...field.value, ...attrs, modelValue: props.modelValue,
      'onUpdate:modelValue': (value: string | number) => emit('update:modelValue', value) })
  },
})

/** 数值输入，清空返回 undefined。min、max 和 step 透传原生控件（any 仅关闭步长限制），precision 控制输出的小数位数。 */
export const ENumberField = defineComponent({
  name: 'ENumberField', inheritAttrs: false,
  props: { modelValue: Number, precision: Number, step: [Number, String] as PropType<number | 'any'>, min: Number, max: Number },
  emits: ['update:modelValue'],
  setup(props, { attrs, emit }) {
    const field = useFieldAttrs()
    function input(event: Event) {
      const value = (event.target as HTMLInputElement).valueAsNumber
      const number = props.precision == null ? value : Number(value.toFixed(props.precision))
      emit('update:modelValue', Number.isFinite(number) ? number : undefined)
    }
    return () => h(Input, { ...field.value, ...attrs, type: 'number', modelValue: props.modelValue,
      min: props.min, max: props.max, step: props.step, onInput: input })
  },
})

function temporal(type: 'date' | 'time') {
  return defineComponent({
    name: type === 'date' ? 'EDatePicker' : 'ETimePicker', inheritAttrs: false,
    props: { modelValue: String, clearable: Boolean, disabled: Boolean },
    emits: ['update:modelValue'],
    setup(props, { attrs, emit }) {
      const field = useFieldAttrs()
      const { locale, t } = useBlueLocale()
      return () => {
        const input = h(Input, {
          lang: locale.value, 'aria-label': type === 'date' ? t('请选择日期', 'Choose date') : t('请选择时间', 'Choose time'),
          ...field.value, ...attrs, type, disabled: props.disabled,
          modelValue: type === 'date' ? props.modelValue?.slice(0, 10) : props.modelValue,
          'onUpdate:modelValue': (value: string | number) => emit('update:modelValue', props.clearable && !value ? undefined : value),
        })
        const valueText = type === 'date' ? props.modelValue?.slice(0, 10) : props.modelValue
        if (!props.clearable || !props.modelValue) {
          return h('div', { class: 'contents' }, [input, valueText ? h('span', { class: 'sr-only' }, valueText) : null])
        }
        return h('div', { class: 'flex items-center gap-1' }, [input, h('span', { class: 'sr-only' }, valueText), h(Button, {
          type: 'button', variant: 'ghost', size: 'icon', disabled: props.disabled,
          'aria-label': type === 'date' ? t('清空日期', 'Clear date') : t('清空时间', 'Clear time'), onClick: () => emit('update:modelValue', undefined),
        }, () => h(X))])
      }
    },
  })
}

/** 原生日期选择器，按本地日历日读写 YYYY-MM-DD。 */
export const EDatePicker = temporal('date')
/** 原生时间选择器，默认分钟精度。 */
export const ETimePicker = temporal('time')
