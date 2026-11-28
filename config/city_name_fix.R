# ============================================================================
# config/city_name_fix.R - Dictionary restoring city names truncated by the
# shapefile attribute table (the "name" field is clipped to six characters).
# Used by 02_heatwave/HW_historical.R and
# 05_population_urbanization/pop_exposure.R.
#
# NOTE: the string literals below are verbatim values from the source data and
# the supplied shapefile. They are join keys, not display text, and must not be
# translated; generated output files use English labels (see config_global.R).
# ============================================================================

manual_replace <- c(
  "红河哈尼族彝"   = "红河哈尼族彝族自治州",
  "德宏傣族景颇"   = "德宏傣族景颇族自治州",
  "黔东南苗族侗"   = "黔东南苗族侗族自治州",
  "黔南布依族苗"   = "黔南布依族苗族自治州",
  "恩施土家族苗"   = "恩施土家族苗族自治州",
  "海西蒙古族藏"   = "海西蒙古族藏族自治州",
  "湘西土家族苗"   = "湘西土家族苗族自治州",
  "克孜勒苏柯尔"   = "克孜勒苏柯尔克孜自治州",
  "凉山彝族自治"   = "凉山彝族自治州",
  "甘孜藏族自治"   = "甘孜藏族自治州",
  "阿坝藏族羌族"   = "阿坝藏族羌族自治州",
  "大理白族自治"   = "大理白族自治州",
  "西双版纳傣族"   = "西双版纳傣族自治州",
  "文山壮族苗族"   = "文山壮族苗族自治州",
  "楚雄彝族自治"   = "楚雄彝族自治州",
  "迪庆藏族自治"   = "迪庆藏族自治州",
  "怒江傈僳族自"   = "怒江傈僳族自治州",
  "黔西南布依族"   = "黔西南布依族苗族自治州",
  "延边朝鲜族自"   = "延边朝鲜族自治州",
  "果洛藏族自治"   = "果洛藏族自治州",
  "海南藏族自治"   = "海南藏族自治州",
  "黄南藏族自治"   = "黄南藏族自治州",
  "玉树藏族自治"   = "玉树藏族自治州",
  "海北藏族自治"   = "海北藏族自治州",
  "甘南藏族自治"   = "甘南藏族自治州",
  "临夏回族自治"   = "临夏回族自治州",
  "澳门特别行政"   = "澳门特别行政区",
  "保亭黎族苗族"   = "保亭黎族苗族自治县",
  "陵水黎族自治"   = "陵水黎族自治县",
  "乐东黎族自治"   = "乐东黎族自治县",
  "昌江黎族自治"   = "昌江黎族自治县",
  "白沙黎族自治"   = "白沙黎族自治县",
  "琼中黎族苗族"   = "琼中黎族苗族自治县",
  "香港特别行政"   = "香港特别行政区",
  "昌吉回族自治"   = "昌吉回族自治州",
  "博尔塔拉蒙古"   = "博尔塔拉蒙古自治州",
  "巴音郭楞蒙古"   = "巴音郭楞蒙古自治州",
  "伊犁哈萨克自"   = "伊犁哈萨克自治州",
  "白杨市"         = "白杨市",
  "新星市"         = "新星市"
)

## Non-city features (forest districts etc.) present in the population tables.
exclude_names <- c("莲花山风景林", "中农发山丹马", "太子山天然林")

fix_city_name <- function(x) {
  ifelse(x %in% names(manual_replace), manual_replace[x], x)
}
